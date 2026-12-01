import XCTest
@testable import ResCycler

final class DisplaySafetyTests: XCTestCase {
    let mode = DisplayMode(width: 1470, height: 956, refreshHz: 60, scale: 2, modeIndex: 4)
    func ext(_ x: Int = -1600, degree: Int = 0, width: Int = 1600, height: Int = 900) -> ExternalScreen {
        ExternalScreen(uuid: "EXT", logicalWidth: width, logicalHeight: height, refreshHz: 60, scaling: false, originX: x, originY: 0, degree: degree, modeIndex: 5, colorDepth: 8)
    }
    func setup(_ primary: String = "LAP", x: Int = 0, reason: String? = nil, key: String = "desk") -> DisplaySetup {
        DisplaySetup(builtInX: x, builtInY: 0, builtInWidth: 1470, primaryUUID: primary, unsupportedReason: reason, connectionKey: key)
    }
    func testArrangementUsesDesktopLogicalBoundsAndRetainsPrimary() throws {
        XCTAssertEqual(try arrangementArguments(position: .rightHorizontal, degree: 0, uuid: "LAP", builtInMode: mode, external: ext(), setup: setup()),
                       ["id:LAP mode:4 origin:(0,0) degree:0", "id:EXT mode:5 origin:(1470,0) degree:0"])
        XCTAssertEqual(try arrangementArguments(position: .leftHorizontal, degree: 0, uuid: "LAP", builtInMode: mode, external: ext(0), setup: setup("EXT", x: 1600)),
                       ["id:LAP mode:4 origin:(1600,0) degree:0", "id:EXT mode:5 origin:(0,0) degree:0"])
        XCTAssertEqual(try arrangementArguments(position: .rightVertical, degree: 270, uuid: "LAP", builtInMode: mode, external: ext(0, degree: 270, width: 900, height: 1600), setup: setup("EXT", x: -1470)),
                       ["id:LAP mode:4 origin:(-1470,0) degree:0", "id:EXT mode:5 origin:(0,0) degree:270"])
        XCTAssertEqual(observedPosition(external: ext(0), setup: setup("EXT", x: 1600)), .leftHorizontal)
    }
    func testResolutionRetainsExternalPrimaryAndSharedEdge() throws {
        let next = DisplayMode(width: 1280, height: 832, refreshHz: 60, scale: 2, modeIndex: 4)
        let args = try resolutionArguments(mode: next, uuid: "LAP", external: ext(0), setup: setup("EXT", x: -1470))
        XCTAssertEqual(args, ["id:LAP mode:4 origin:(-1280,0) degree:0", "id:EXT mode:5 origin:(0,0) degree:0"])
        let single = try resolutionArguments(mode: next, uuid: "LAP", external: nil, setup: setup())
        XCTAssertEqual(single.count, 1)
        XCTAssertTrue(single[0].contains("degree:0"))
        XCTAssertThrowsError(try resolutionArguments(mode: next, uuid: "LAP", external: nil, setup: setup(reason: "mirrored")))
    }
    func testRotationCommandUsesCompleteObservedProfile() throws {
        let args = try arrangementArguments(position: .rightVertical, degree: 90, uuid: "LAP", builtInMode: mode, external: ext(), setup: setup())
        XCTAssertEqual(args, ["id:LAP mode:4 origin:(0,0) degree:0", "id:EXT res:900x1600 hz:60 color_depth:8 scaling:off origin:(1470,0) degree:90"])
        let unknown = ExternalScreen(uuid: "EXT", logicalWidth: 1600, logicalHeight: 900, refreshHz: 60, scaling: false, originX: -1600, originY: 0, degree: 0)
        XCTAssertThrowsError(try arrangementArguments(position: .rightVertical, degree: 90, uuid: "LAP", builtInMode: mode, external: unknown, setup: setup()))
    }
    func testParserAcceptsModeWithoutRefreshRate() {
        let text = """
        Persistent screen id: AAA
        Type: MacBook built in screen
        Resolution: 1470x956
        mode 6: res:1470x956 color_depth:8 scaling:on <-- current mode
        """
        let parsed = DisplayPlacerParser.parse(listOutput: text, builtInUUIDHint: "AAA")
        XCTAssertEqual(parsed.currentMode?.modeIndex, 6)
        XCTAssertEqual(parsed.currentMode?.refreshHz, 0)
    }

    func testParserCountsAllExternalBlocksIncludingUnparseable() {
        let source = """
        Persistent screen id: AAA
        Type: MacBook built in screen
        Resolution: 1470x956
        mode 0: res:1470x956 hz:60 scaling:on <-- current mode

        Persistent screen id: BBB
        Enabled: true
        Resolution: 1600x900
        Hertz: 60
        Color Depth: 8
        mode 5: res:1600x900 hz:60 color_depth:8 <-- current mode
        Origin: (-1600,0)
        Rotation: 0

        Persistent screen id: CCC
        Enabled: true
        """
        let parsed = DisplayPlacerParser.parse(listOutput: source, builtInUUIDHint: "AAA")
        XCTAssertEqual(parsed.externalBlockCount, 2)
        XCTAssertEqual(parsed.externals.count, 1)
    }

    func testRunnerDrainsBothPipesAndRecoversAfterFailureTimeoutAndCancellation() async throws {
        let runner = ProcessRunner()
        let python = URL(fileURLWithPath: "/usr/bin/python3")
        let out = try await runner.run(python, arguments: ["-c", "import os; os.write(1, b'o'*300000); os.write(2, b'e'*300000)"], timeout: 10)
        XCTAssertEqual(out.utf8.count, 300000)
        do { _ = try await runner.run(URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", "echo useful-error >&2; exit 7"], timeout: 3); XCTFail("expected failure") }
        catch { XCTAssertTrue(error.localizedDescription.contains("useful-error")) }
        do { _ = try await runner.run(URL(fileURLWithPath: "/bin/sleep"), arguments: ["10"], timeout: 0.1); XCTFail("expected timeout") }
        catch { XCTAssertTrue(error.localizedDescription.contains("timed out")) }
        let task = Task { try await runner.run(URL(fileURLWithPath: "/bin/sleep"), arguments: ["10"], timeout: 3) }
        try await Task.sleep(nanoseconds: 100_000_000)
        task.cancel()
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch { XCTAssertTrue(error is CancellationError) }
        let recovered = try await runner.run(URL(fileURLWithPath: "/bin/echo"), arguments: ["recovered"])
        XCTAssertEqual(recovered, "recovered\n")
    }
}

@MainActor
final class ArrangementStateTests: XCTestCase {
    final class Fake: DisplayService {
        var state: DisplayState
        var attempts: [(ArrangePosition, Int)] = []
        var rejects = false
        init(_ state: DisplayState) { self.state = state }
        func load() async throws -> DisplayState { state }
        func apply(_ mode: DisplayMode) async throws {}
        func arrangeExternal(position: ArrangePosition, degree: Int) async throws {
            attempts.append((position, degree))
            if rejects { throw DisplayServiceError.verification("Rejected") }
            guard case .builtInFound(let id, let modes, let current, let old?, let setup) = state else { return }
            let width = effectiveHorizontalExtent(applying: degree, on: old)
            let height = width == old.logicalWidth ? old.logicalHeight : old.logicalWidth
            let x = position.side == .left ? -width : setup.builtInWidth
            let ext = ExternalScreen(uuid: old.uuid, logicalWidth: width, logicalHeight: height, refreshHz: old.refreshHz, scaling: old.scaling, originX: x, originY: 0, degree: degree, modeIndex: 5, colorDepth: 8)
            state = .builtInFound(uuid: id, modes: modes, current: current, external: ext, setup: setup)
        }
    }
    let mode = DisplayMode(width: 1470, height: 956, refreshHz: 60, scale: 2, modeIndex: 4)
    func state(degree: Int = 270, x: Int = -900, reason: String? = nil, key: String = "desk") -> DisplayState {
        let ext = ExternalScreen(uuid: "EXT", logicalWidth: 900, logicalHeight: 1600, refreshHz: 60, scaling: false, originX: x, originY: 0, degree: degree, modeIndex: 5, colorDepth: 8)
        let setup = DisplaySetup(builtInX: 0, builtInY: 0, builtInWidth: 1470, primaryUUID: "LAP", unsupportedReason: reason, connectionKey: key)
        return .builtInFound(uuid: "LAP", modes: [mode], current: mode, external: ext, setup: setup)
    }
    func defaults() -> UserDefaults { UserDefaults(suiteName: UUID().uuidString)! }
    func testFreshAndDisabledRestoreNeverWrite() async {
        let service = Fake(state())
        let store = PresetStore(defaults: defaults())
        let app = AppState(displayService: service, presetStore: store, startMonitoring: false)
        for _ in 0..<3 { await app.refresh() }
        XCTAssertNil(store.externalArrangement)
        XCTAssertTrue(service.attempts.isEmpty)
        store.externalArrangement = .rightVertical
        store.autoRestore = false
        await app.refresh()
        XCTAssertTrue(service.attempts.isEmpty)
    }
    func testSideChangeKeeps270AndFailureDoesNotReplaceSavedPreferenceOrRetry() async {
        let service = Fake(state())
        let store = PresetStore(defaults: defaults())
        let app = AppState(displayService: service, presetStore: store, startMonitoring: false)
        await app.applyArrangement(.rightVertical)
        XCTAssertEqual(service.attempts.last?.1, 270)
        XCTAssertEqual(store.externalArrangement, .rightVertical)
        service.rejects = true
        await app.applyArrangement(.leftHorizontal)
        XCTAssertEqual(store.externalArrangement, .rightVertical)
        XCTAssertNotNil(app.errorMessage)
        service.state = state()
        let count = service.attempts.count
        for _ in 0..<3 { await app.refresh() }
        XCTAssertEqual(service.attempts.count, count)
        XCTAssertNotNil(app.errorMessage)
        service.rejects = false
        await app.applyArrangement(.leftVertical)
        XCTAssertEqual(store.externalArrangement, .leftVertical)
        XCTAssertNil(app.errorMessage)
    }
    func testMigrationWaitsAndInheritsAngle() async {
        let values = defaults()
        values.set("right", forKey: "externalArrangement.v1")
        let store = PresetStore(defaults: values)
        let service = Fake(.noBuiltInDisplay)
        let app = AppState(displayService: service, presetStore: store, startMonitoring: false)
        await app.refresh()
        XCTAssertNil(store.externalArrangement)
        service.state = state()
        await app.refresh()
        XCTAssertEqual(store.externalArrangement, .rightVertical)
        XCTAssertEqual(service.attempts.last?.1, 270)
        XCTAssertEqual(store.rememberedDegree(for: .vertical), 270)
    }
    func testRestorationUsesSavedAngleAndRetriesOnDifferentConnection() async {
        let service = Fake(state(degree: 90, x: 1470))
        let store = PresetStore(defaults: defaults())
        store.externalArrangement = .rightVertical
        store.rememberDegree(270)
        let app = AppState(displayService: service, presetStore: store, startMonitoring: false)
        service.rejects = true
        await app.refresh()
        XCTAssertEqual(service.attempts.last?.1, 270)
        await app.refresh()
        XCTAssertEqual(service.attempts.count, 1)
        service.rejects = false
        service.state = state(degree: 90, x: 1470, key: "different-desk")
        await app.refresh()
        XCTAssertEqual(service.attempts.count, 2)
        XCTAssertEqual(service.attempts.last?.1, 270)
        XCTAssertNil(app.errorMessage)
    }

    func testV2AndUnsupportedSetup() async {
        let values = defaults()
        values.set("rightVertical", forKey: "externalArrangement.v2")
        let store = PresetStore(defaults: values)
        XCTAssertEqual(store.externalArrangement, .rightVertical)
        let service = Fake(state(reason: "Mirrored"))
        let app = AppState(displayService: service, presetStore: store, startMonitoring: false)
        await app.refresh()
        await app.applyArrangement(.leftVertical)
        XCTAssertTrue(service.attempts.isEmpty)
        XCTAssertEqual(app.errorMessage, "Mirrored")
    }
}
