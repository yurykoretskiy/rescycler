import Foundation
import SwiftUI
import Combine
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let cycleResolution = Self("cycleResolution", default: .init(.r, modifiers: [.control, .option, .command]))
}

@MainActor
final class AppState: ObservableObject {
    @Published var displayState: DisplayState = .noBuiltInDisplay
    @Published var presetStore: PresetStore
    @Published var errorMessage: String?
    private let displayService: DisplayService
    private var pollTask: Task<Void, Never>?
    private var storeObservation: AnyCancellable?
    private var busy = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var failedConnection: String?
    private var lastConnection: String?

    init(displayService: DisplayService, presetStore: PresetStore = PresetStore(), startMonitoring: Bool = true) {
        self.displayService = displayService
        self.presetStore = presetStore
        storeObservation = presetStore.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        if startMonitoring {
            Task { await refresh() }
            startPolling()
            KeyboardShortcuts.onKeyUp(for: .cycleResolution) { [weak self] in
                guard let self, self.presetStore.cycleShortcutEnabled else { return }
                Task { await self.cycle() }
            }
        }
    }
    deinit { pollTask?.cancel() }

    private func updateState(_ state: DisplayState) {
        displayState = state
        if case .builtInFound(_, let modes, _, _, let setup) = state {
            presetStore.reconcile(against: modes)
            if lastConnection != nil && lastConnection != setup.connectionKey {
                failedConnection = nil
                errorMessage = nil
            }
            lastConnection = setup.connectionKey
        } else if lastConnection != nil {
            lastConnection = nil
            failedConnection = nil
            errorMessage = nil
        }
    }

    private func acquire() async {
        if !busy { busy = true; return }
        await withCheckedContinuation { waiters.append($0) }
    }

    private func release() {
        if waiters.isEmpty { busy = false }
        else { waiters.removeFirst().resume() }
    }

    func refresh() async {
        guard !busy else { return }
        busy = true
        defer { release() }
        do {
            updateState(try await displayService.load())
            guard case .builtInFound(let uuid, _, _, let ext?, let setup) = displayState,
                  setup.unsupportedReason == nil else { return }
            if let pendingSide = presetStore.pendingMigrationSide {
                let orientation: ArrangeOrientation = (ext.degree == 90 || ext.degree == 270) ? .vertical : .horizontal
                presetStore.completeMigration(with: .from(side: pendingSide, orientation: orientation))
                presetStore.rememberDegree(ext.degree)
            }
            guard presetStore.autoRestore, let preferred = presetStore.externalArrangement,
                  failedConnection != setup.connectionKey else { return }
            let desiredDegree = presetStore.rememberedDegree(for: preferred.orientation) ?? degree(for: preferred, current: ext)
            guard !arrangementMatches(position: preferred, degree: desiredDegree, uuid: uuid, external: ext, setup: setup) else {
                if presetStore.rememberedDegree(for: preferred.orientation) == nil { presetStore.rememberDegree(ext.degree) }
                return
            }
            await performArrangement(preferred, degree: desiredDegree, connection: setup.connectionKey, save: false)
        } catch { errorMessage = error.localizedDescription }
    }

    func apply(_ mode: DisplayMode) async {
        await acquire()
        defer { release() }
        do {
            try await displayService.apply(mode)
            updateState(try await displayService.load())
            errorMessage = nil
        } catch { errorMessage = error.localizedDescription }
    }

    func cycle() async {
        guard case .builtInFound(_, _, let current, _, _) = displayState,
              let next = presetStore.cycleNext(from: current) else { return }
        await apply(next)
    }

    func applyArrangement(_ position: ArrangePosition) async {
        await acquire()
        defer { release() }
        failedConnection = nil
        do {
            updateState(try await displayService.load())
            guard case .builtInFound(_, _, _, let ext?, let setup) = displayState else {
                errorMessage = "Connect one active external display to arrange it."
                return
            }
            if let reason = setup.unsupportedReason { errorMessage = reason; return }
            await performArrangement(position, degree: degree(for: position, current: ext), connection: setup.connectionKey, save: true, previousDegree: ext.degree)
        } catch { errorMessage = error.localizedDescription }
    }

    private func degree(for position: ArrangePosition, current: ExternalScreen) -> Int {
        let orientation: ArrangeOrientation = (current.degree == 90 || current.degree == 270) ? .vertical : .horizontal
        if position.orientation == orientation { return current.degree }
        return presetStore.rememberedDegree(for: position.orientation) ?? position.degree
    }

    private func performArrangement(_ position: ArrangePosition, degree: Int, connection: String, save: Bool, previousDegree: Int? = nil) async {
        do {
            try await displayService.arrangeExternal(position: position, degree: degree)
            let state = try await displayService.load()
            updateState(state)
            guard case .builtInFound(let uuid, _, _, let ext?, let setup) = state,
                  setup.connectionKey == connection,
                  arrangementMatches(position: position, degree: degree, uuid: uuid, external: ext, setup: setup) else {
                throw DisplayServiceError.verification("The requested display arrangement was not observed. Check the displays and try again.")
            }
            if save {
                if let previousDegree { presetStore.rememberDegree(previousDegree) }
                presetStore.externalArrangement = position
            }
            presetStore.rememberDegree(degree)
            failedConnection = nil
            errorMessage = nil
        } catch {
            if let state = try? await displayService.load() { updateState(state) }
            if case .builtInFound(_, _, _, _, let setup) = displayState { failedConnection = setup.connectionKey }
            else { failedConnection = connection }
            errorMessage = error.localizedDescription
        }
    }

    private func startPolling() {
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if !Task.isCancelled { await self?.refresh() }
            }
        }
    }
}
