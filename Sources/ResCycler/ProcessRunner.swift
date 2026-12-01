import Foundation
import Darwin

/// Each request owns its process and concurrently drains both pipes. The worker
/// is the sole continuation owner, including launch, timeout and cancellation.
final class ProcessRunner {
    private final class Request: @unchecked Sendable {
        let lock = NSLock()
        var process: Process?
        var cancelled = false
        func cancel() {
            lock.lock()
            cancelled = true
            let running = process
            if let running, running.isRunning { kill(running.processIdentifier, SIGKILL) }
            lock.unlock()
        }
    }

    func run(_ url: URL, arguments: [String], timeout: TimeInterval = 15) async throws -> String {
        let request = Request()
        return try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let process = Process()
                    process.executableURL = url
                    process.arguments = arguments
                    let output = Pipe(), errors = Pipe()
                    process.standardOutput = output
                    process.standardError = errors
                    let finished = DispatchSemaphore(value: 0)
                    process.terminationHandler = { _ in finished.signal() }
                    request.lock.lock()
                    if request.cancelled {
                        request.lock.unlock()
                        continuation.resume(throwing: CancellationError())
                        return
                    }
                    request.process = process
                    do {
                        try process.run()
                    } catch {
                        request.process = nil
                        request.lock.unlock()
                        continuation.resume(throwing: error)
                        return
                    }
                    request.lock.unlock()
                    // Close the parent's write descriptors so readers see EOF on exit.
                    try? output.fileHandleForWriting.close()
                    try? errors.fileHandleForWriting.close()
                    let group = DispatchGroup()
                    let capture = Capture()
                    // Nonblocking reads let us stop even if a child inherits a pipe.
                    func drain(_ handle: FileHandle) -> Data {
                        let fd = handle.fileDescriptor
                        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
                        var result = Data()
                        var buffer = [UInt8](repeating: 0, count: 16384)
                        while true {
                            let count = read(fd, &buffer, buffer.count)
                            if count > 0 { result.append(contentsOf: buffer.prefix(count)); continue }
                            if count == 0 { break }
                            if errno == EINTR { continue }
                            if errno == EAGAIN {
                                if !process.isRunning { break }
                                usleep(10_000)
                                continue
                            }
                            break
                        }
                        return result
                    }
                    group.enter()
                    DispatchQueue.global().async {
                        capture.setOut(drain(output.fileHandleForReading))
                        group.leave()
                    }
                    group.enter()
                    DispatchQueue.global().async {
                        capture.setErr(drain(errors.fileHandleForReading))
                        group.leave()
                    }
                    let timedOut = finished.wait(timeout: .now() + timeout) == .timedOut
                    if timedOut {
                        if process.isRunning { process.terminate() }
                        if finished.wait(timeout: .now() + 1) == .timedOut, process.isRunning {
                            kill(process.processIdentifier, SIGKILL)
                            _ = finished.wait(timeout: .now() + 1)
                        }
                    }
                    group.wait()
                    try? output.fileHandleForReading.close()
                    try? errors.fileHandleForReading.close()
                    request.lock.lock()
                    request.process = nil
                    let cancelled = request.cancelled
                    request.lock.unlock()
                    if cancelled { continuation.resume(throwing: CancellationError()) }
                    else if timedOut { continuation.resume(throwing: DisplayServiceError.timeout) }
                    else if process.terminationStatus != 0 {
                        let message = String(decoding: capture.err, as: UTF8.self)
                        continuation.resume(throwing: DisplayServiceError.displayplacerFailed(exitCode: process.terminationStatus, stderr: message))
                    } else { continuation.resume(returning: String(decoding: capture.out, as: UTF8.self)) }
                }
            }
        }, onCancel: { request.cancel() })
    }

    private final class Capture: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var out = Data()
        private(set) var err = Data()
        func setOut(_ data: Data) { lock.lock(); out = data; lock.unlock() }
        func setErr(_ data: Data) { lock.lock(); err = data; lock.unlock() }
    }
}
