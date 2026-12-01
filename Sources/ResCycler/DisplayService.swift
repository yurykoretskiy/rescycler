import Foundation
import CoreGraphics
import ColorSync

struct ExternalScreen: Equatable {
    let uuid: String
    let logicalWidth: Int
    let logicalHeight: Int
    let refreshHz: Int
    let scaling: Bool
    let originX: Int
    let originY: Int
    let degree: Int
    let modeIndex: Int?
    let modeWidth: Int
    let modeHeight: Int
    let colorDepth: Int

    init(uuid: String, logicalWidth: Int, logicalHeight: Int, refreshHz: Int, scaling: Bool,
         originX: Int, originY: Int, degree: Int, modeIndex: Int? = nil,
         modeWidth: Int? = nil, modeHeight: Int? = nil, colorDepth: Int = 0) {
        self.uuid = uuid; self.logicalWidth = logicalWidth; self.logicalHeight = logicalHeight
        self.refreshHz = refreshHz; self.scaling = scaling; self.originX = originX; self.originY = originY
        self.degree = degree; self.modeIndex = modeIndex; self.modeWidth = modeWidth ?? logicalWidth
        self.modeHeight = modeHeight ?? logicalHeight; self.colorDepth = colorDepth
    }
}

enum ArrangeSide: Equatable { case left, right }
enum ArrangeOrientation: Equatable { case horizontal, vertical }

enum ArrangePosition: String, Codable, CaseIterable {
    case leftHorizontal, leftVertical, rightHorizontal, rightVertical

    var side: ArrangeSide {
        switch self {
        case .leftHorizontal, .leftVertical: return .left
        case .rightHorizontal, .rightVertical: return .right
        }
    }

    var orientation: ArrangeOrientation {
        switch self {
        case .leftHorizontal, .rightHorizontal: return .horizontal
        case .leftVertical, .rightVertical: return .vertical
        }
    }

    var degree: Int { orientation == .vertical ? 90 : 0 }

    static func from(side: ArrangeSide, orientation: ArrangeOrientation) -> ArrangePosition {
        switch (side, orientation) {
        case (.left, .horizontal):  return .leftHorizontal
        case (.left, .vertical):    return .leftVertical
        case (.right, .horizontal): return .rightHorizontal
        case (.right, .vertical):   return .rightVertical
        }
    }
}

struct DisplaySetup: Equatable {
    let builtInX: Int
    let builtInY: Int
    let builtInWidth: Int
    let builtInDegree: Int
    let primaryUUID: String
    let unsupportedReason: String?
    // Identity of the connected setup, independent of its current arrangement.
    let connectionKey: String
    init(builtInX: Int, builtInY: Int, builtInWidth: Int, builtInDegree: Int = 0, primaryUUID: String, unsupportedReason: String?, connectionKey: String) {
        self.builtInX = builtInX; self.builtInY = builtInY; self.builtInWidth = builtInWidth
        self.builtInDegree = builtInDegree; self.primaryUUID = primaryUUID
        self.unsupportedReason = unsupportedReason; self.connectionKey = connectionKey
    }
}

enum DisplayState: Equatable {
    case builtInFound(uuid: String, modes: [DisplayMode], current: DisplayMode, external: ExternalScreen?, setup: DisplaySetup)
    case noBuiltInDisplay
}

enum DisplayServiceError: Error, LocalizedError {
    case displayplacerMissing
    case displayplacerFailed(exitCode: Int32, stderr: String)
    case timeout
    case unsupported(String)
    case verification(String)

    var errorDescription: String? {
        switch self {
        case .timeout: return "displayplacer timed out. Try again."
        case .unsupported(let reason): return reason
        case .verification(let reason): return reason
        case .displayplacerMissing: return "displayplacer binary missing from app bundle."
        case .displayplacerFailed(let code, let err): return "displayplacer exited \(code): \(err)"
        }
    }
}

protocol DisplayService {
    func load() async throws -> DisplayState
    func apply(_ mode: DisplayMode) async throws
    func arrangeExternal(position: ArrangePosition, degree: Int) async throws
}

// MARK: - Parser (pure; exposed for tests)

enum DisplayPlacerParser {
    struct Parsed {
        let builtInUUID: String?
        let modes: [DisplayMode]
        let currentMode: DisplayMode?
        let externals: [ExternalScreen]
        let externalBlockCount: Int
    }

    static func parse(listOutput text: String, builtInUUIDHint: String?) -> Parsed {
        let screens = text.components(separatedBy: "\n\n")

        var builtInUUID: String?
        var builtInModes: [DisplayMode] = []
        var builtInCurrent: DisplayMode?
        var externals: [ExternalScreen] = []
        var externalBlockCount = 0

        for screen in screens {
            guard let uuid = firstGroup(in: screen, pattern: #"Persistent screen id: ([A-F0-9-]+)"#) else { continue }
            let isBuiltIn = screen.contains("Type: MacBook built in screen") || (builtInUUIDHint == uuid)

            if isBuiltIn && builtInUUID == nil {
                let parsed = parseBuiltIn(screen: screen, uuid: uuid)
                builtInUUID = parsed.uuid
                builtInModes = parsed.modes
                builtInCurrent = parsed.current
            } else if !isBuiltIn {
                if firstGroup(in: screen, pattern: #"Enabled: (\w+)"#) != "false" {
                    externalBlockCount += 1
                    if let ext = parseExternal(screen: screen, uuid: uuid) { externals.append(ext) }
                }
            }
        }

        return Parsed(builtInUUID: builtInUUID,
                      modes: builtInModes,
                      currentMode: builtInCurrent,
                      externals: externals, externalBlockCount: externalBlockCount)
    }

    private static func parseBuiltIn(screen: String, uuid: String) -> (uuid: String, modes: [DisplayMode], current: DisplayMode?) {
        let modeRegex = try! NSRegularExpression(
            pattern: #"mode (\d+): res:(\d+)x(\d+)(?: hz:(\d+))?[^\n]*"#
        )
        let ns = screen as NSString
        var modes: [DisplayMode] = []
        var currentFromMarker: DisplayMode?
        modeRegex.enumerateMatches(in: screen, range: NSRange(location: 0, length: ns.length)) { match, _, _ in
            guard let m = match else { return }
            let line = ns.substring(with: m.range)
            let index = Int(ns.substring(with: m.range(at: 1)))!
            let w = Int(ns.substring(with: m.range(at: 2)))!
            let h = Int(ns.substring(with: m.range(at: 3)))!
            let hz = m.range(at: 4).location == NSNotFound ? 0 : Int(ns.substring(with: m.range(at: 4)))!
            let scale: Double = line.contains("scaling:on") ? 2.0 : 1.0
            let mode = DisplayMode(width: w, height: h, refreshHz: hz, scale: scale, modeIndex: index)
            modes.append(mode)
            if line.contains("<-- current mode") {
                currentFromMarker = mode
            }
        }

        let current: DisplayMode?
        if let cm = currentFromMarker {
            current = cm
        } else if let wStr = firstGroup(in: screen, pattern: #"Resolution: (\d+)x(\d+)"#, group: 1),
                  let hStr = firstGroup(in: screen, pattern: #"Resolution: (\d+)x(\d+)"#, group: 2),
                  let w = Int(wStr), let h = Int(hStr) {
            let topScaling = screen.range(of: "Scaling: on") != nil ? 2.0 : 1.0
            current = modes.first { $0.width == w && $0.height == h && abs($0.scale - topScaling) < 0.001 }
                ?? modes.first { $0.width == w && $0.height == h }
        } else {
            current = nil
        }

        var seen = Set<String>()
        let deduped = modes.filter { seen.insert($0.id).inserted }
        return (uuid, deduped, current)
    }

    private static func parseExternal(screen: String, uuid: String) -> ExternalScreen? {
        if let enabled = firstGroup(in: screen, pattern: #"Enabled: (\w+)"#), enabled != "true" {
            return nil
        }
        guard let wStr = firstGroup(in: screen, pattern: #"Resolution: (\d+)x(\d+)"#, group: 1),
              let hStr = firstGroup(in: screen, pattern: #"Resolution: (\d+)x(\d+)"#, group: 2),
              let w = Int(wStr), let h = Int(hStr) else { return nil }
        let hz = Int(firstGroup(in: screen, pattern: #"Hertz: (\d+)"#) ?? "0") ?? 0
        guard let indexString = firstGroup(in: screen, pattern: #"mode (\d+):[^\n]*<-- current mode"#),
              let index = Int(indexString),
              let mw = firstGroup(in: screen, pattern: #"mode \d+: res:(\d+)x(\d+)[^\n]*<-- current mode"#, group: 1).flatMap(Int.init),
              let mh = firstGroup(in: screen, pattern: #"mode \d+: res:(\d+)x(\d+)[^\n]*<-- current mode"#, group: 2).flatMap(Int.init),
              let depth = firstGroup(in: screen, pattern: #"Color Depth: (\d+)"#).flatMap(Int.init) else { return nil }
        let scalingOn = screen.range(of: "Scaling: on") != nil
        guard let oxStr = firstGroup(in: screen, pattern: #"Origin: \(([\-0-9]+),([\-0-9]+)\)"#, group: 1),
              let oyStr = firstGroup(in: screen, pattern: #"Origin: \(([\-0-9]+),([\-0-9]+)\)"#, group: 2),
              let ox = Int(oxStr), let oy = Int(oyStr) else { return nil }
        let degree = Int(firstGroup(in: screen, pattern: #"Rotation: (\d+)"#) ?? "0") ?? 0
        return ExternalScreen(uuid: uuid,
                              logicalWidth: w,
                              logicalHeight: h,
                              refreshHz: hz,
                              scaling: scalingOn,
                              originX: ox,
                              originY: oy,
                              degree: degree, modeIndex: index, modeWidth: mw, modeHeight: mh, colorDepth: depth)
    }

    private static func firstGroup(in text: String, pattern: String, group: Int = 1) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges > group else { return nil }
        return ns.substring(with: m.range(at: group))
    }
}

/// Resolves the external screen's effective horizontal extent after the chosen rotation
/// is applied. Reported `logicalWidth`/`logicalHeight` reflect the screen's *current* rotation,
/// so the swap depends on the delta between current and target degree.
func effectiveHorizontalExtent(applying targetDegree: Int, on ext: ExternalScreen) -> Int {
    let currentlyPortrait = (ext.degree == 90 || ext.degree == 270)
    let willBePortrait = (targetDegree == 90 || targetDegree == 270)
    if currentlyPortrait == willBePortrait {
        return ext.logicalWidth
    } else {
        return ext.logicalHeight
    }
}

// MARK: - Geometry and command construction

func observedPosition(external: ExternalScreen, setup: DisplaySetup) -> ArrangePosition? {
    guard external.originX != setup.builtInX else { return nil }
    let side: ArrangeSide = external.originX < setup.builtInX ? .left : .right
    let orientation: ArrangeOrientation = (external.degree == 90 || external.degree == 270) ? .vertical : .horizontal
    return .from(side: side, orientation: orientation)
}

func arrangementMatches(position: ArrangePosition, degree: Int, uuid: String, external: ExternalScreen, setup: DisplaySetup) -> Bool {
    guard setup.unsupportedReason == nil, external.degree == degree,
          setup.builtInY == 0, external.originY == 0,
          observedPosition(external: external, setup: setup) == position else { return false }
    guard (setup.primaryUUID == uuid && setup.builtInX == 0) ||
          (setup.primaryUUID == external.uuid && external.originX == 0) else { return false }
    return position.side == .right
        ? external.originX == setup.builtInX + setup.builtInWidth
        : setup.builtInX == external.originX + external.logicalWidth
}

func arrangementArguments(position: ArrangePosition, degree: Int, uuid: String, builtInMode: DisplayMode,
                          external: ExternalScreen, setup: DisplaySetup) throws -> [String] {
    if let reason = setup.unsupportedReason { throw DisplayServiceError.unsupported(reason) }
    let width = effectiveHorizontalExtent(applying: degree, on: external)
    let builtInX: Int
    let externalX: Int
    if setup.primaryUUID == uuid {
        builtInX = 0
        externalX = position.side == .right ? setup.builtInWidth : -width
    } else if setup.primaryUUID == external.uuid {
        externalX = 0
        builtInX = position.side == .right ? -setup.builtInWidth : width
    } else {
        throw DisplayServiceError.unsupported("The primary display could not be identified.")
    }
    guard let builtInIndex = builtInMode.modeIndex, let externalIndex = external.modeIndex else {
        throw DisplayServiceError.unsupported("The current display modes could not be identified safely.")
    }
    let extMode: String
    if (degree == 90 || degree == 270) == (external.degree == 90 || external.degree == 270) {
        extMode = "mode:\(externalIndex)"
    } else {
        let hz = external.refreshHz > 0 ? " hz:\(external.refreshHz)" : ""
        extMode = "res:\(external.modeHeight)x\(external.modeWidth)\(hz) color_depth:\(external.colorDepth) scaling:\(external.scaling ? "on" : "off")"
    }
    return ["id:\(uuid) mode:\(builtInIndex) origin:(\(builtInX),0) degree:\(setup.builtInDegree)",
            "id:\(external.uuid) \(extMode) origin:(\(externalX),0) degree:\(degree)"]
}

func resolutionArguments(mode: DisplayMode, uuid: String, external: ExternalScreen?, setup: DisplaySetup) throws -> [String] {
    if let reason = setup.unsupportedReason { throw DisplayServiceError.unsupported(reason) }
    guard let modeIndex = mode.modeIndex else { throw DisplayServiceError.unsupported("The requested display mode could not be identified safely.") }
    var builtInX = setup.builtInX
    var extX = external?.originX ?? 0
    if let external {
        // Keep adjoining edges adjoining as the laptop's logical width changes.
        if external.originX >= setup.builtInX + setup.builtInWidth {
            if setup.primaryUUID == uuid { extX = mode.width }
            else if setup.primaryUUID == external.uuid { builtInX = -mode.width }
        }
    }
    var args = ["id:\(uuid) mode:\(modeIndex) origin:(\(builtInX),\(setup.builtInY)) degree:\(setup.builtInDegree)"]
    if let external {
        guard let index = external.modeIndex else { throw DisplayServiceError.unsupported("The external display mode could not be identified safely.") }
        args.append("id:\(external.uuid) mode:\(index) origin:(\(extX),\(external.originY)) degree:\(external.degree)")
    }
    return args
}

// MARK: - Runtime

final class DisplayPlacerService: DisplayService {
    private let binaryURL: URL
    private let runner: ProcessRunner

    init() throws {
        guard let url = AppResources.bundle.url(forResource: "displayplacer", withExtension: nil) else {
            throw DisplayServiceError.displayplacerMissing
        }
        binaryURL = url
        runner = ProcessRunner()
    }

    func load() async throws -> DisplayState {
        let snapshot = try displaySnapshot()
        guard let builtIn = snapshot.displays.first(where: { $0.builtIn }) else { return .noBuiltInDisplay }
        let output = try await runner.run(binaryURL, arguments: ["list"])
        let parsed = DisplayPlacerParser.parse(listOutput: output, builtInUUIDHint: builtIn.uuid)
        guard let uuid = parsed.builtInUUID, uuid == builtIn.uuid, let current = parsed.currentMode, !parsed.modes.isEmpty else {
            return .noBuiltInDisplay
        }
        let others = snapshot.displays.filter { !$0.builtIn }
        let reason: String?
        if snapshot.mirrored { reason = "Mirrored displays are not supported for automatic or manual display changes." }
        else if others.count > 1 || parsed.externalBlockCount > 1 { reason = "Connect only one external display to change arrangements." }
        else if others.count != parsed.externalBlockCount || parsed.externals.count != others.count { reason = "The connected display setup could not be identified safely." }
        else if snapshot.primaryUUID != uuid && !others.contains(where: { $0.uuid == snapshot.primaryUUID }) { reason = "The primary display could not be identified." }
        else if let other = others.first,
                (other.x == builtIn.x || (other.x < builtIn.x + builtIn.width && builtIn.x < other.x + other.width && other.y < builtIn.y + builtIn.height && builtIn.y < other.y + other.height)) {
            reason = "The display layout is ambiguous. Arrange the screens independently in System Settings."
        } else { reason = nil }
        let ext: ExternalScreen?
        if reason == nil, let cg = others.first, let listed = parsed.externals.first, cg.uuid == listed.uuid {
            ext = ExternalScreen(uuid: listed.uuid, logicalWidth: cg.width, logicalHeight: cg.height,
                                 refreshHz: listed.refreshHz, scaling: listed.scaling, originX: cg.x,
                                 originY: cg.y, degree: listed.degree, modeIndex: listed.modeIndex, modeWidth: listed.modeWidth, modeHeight: listed.modeHeight, colorDepth: listed.colorDepth)
        } else { ext = nil }
        let finalReason = reason ?? (others.count == 1 && ext == nil ? "The external display could not be identified safely." : nil)
        let key = snapshot.displays.map(\.uuid).sorted().joined(separator: ",") + ":\(snapshot.primaryUUID):\(snapshot.mirrored):\(parsed.externalBlockCount)"
        let setup = DisplaySetup(builtInX: builtIn.x, builtInY: builtIn.y, builtInWidth: builtIn.width, builtInDegree: builtIn.degree,
                                 primaryUUID: snapshot.primaryUUID, unsupportedReason: finalReason, connectionKey: key)
        return .builtInFound(uuid: uuid, modes: parsed.modes, current: current, external: ext, setup: setup)
    }

    func apply(_ mode: DisplayMode) async throws {
        guard case .builtInFound(let uuid, let modes, _, let ext, let setup) = try await load() else {
            throw DisplayServiceError.unsupported("No active built-in display detected.")
        }
        guard let selected = modes.first(where: { $0.matches(mode) }) else { throw DisplayServiceError.unsupported("That resolution is no longer available.") }
        let args = try resolutionArguments(mode: selected, uuid: uuid, external: ext, setup: setup)
        _ = try await runner.run(binaryURL, arguments: args)
        var expectedBuiltInX = setup.builtInX
        var expectedExternalX = ext?.originX
        if let ext, ext.originX >= setup.builtInX + setup.builtInWidth {
            if setup.primaryUUID == uuid { expectedExternalX = selected.width }
            else if setup.primaryUUID == ext.uuid { expectedBuiltInX = -selected.width }
        }
        for _ in 0..<5 {
            try await Task.sleep(nanoseconds: 300_000_000)
            if case .builtInFound(_, _, let current, let afterExt, let after) = try await load(),
               current.matches(mode), after.unsupportedReason == nil,
               after.connectionKey == setup.connectionKey, after.primaryUUID == setup.primaryUUID,
               after.builtInX == expectedBuiltInX, after.builtInY == setup.builtInY,
               after.builtInDegree == setup.builtInDegree,
               afterExt?.uuid == ext?.uuid, afterExt?.originX == expectedExternalX,
               afterExt?.originY == ext?.originY, afterExt?.degree == ext?.degree,
               afterExt?.modeWidth == ext?.modeWidth, afterExt?.modeHeight == ext?.modeHeight,
               afterExt?.refreshHz == ext?.refreshHz, afterExt?.colorDepth == ext?.colorDepth,
               afterExt?.scaling == ext?.scaling { return }
        }
        throw DisplayServiceError.verification("The requested resolution or primary display could not be verified.")
    }

    func arrangeExternal(position: ArrangePosition, degree: Int) async throws {
        guard case .builtInFound(let uuid, _, let current, let ext?, let setup) = try await load() else {
            throw DisplayServiceError.unsupported("Connect one active external display to arrange it.")
        }
        let args = try arrangementArguments(position: position, degree: degree, uuid: uuid, builtInMode: current, external: ext, setup: setup)
        let expectedWidth = effectiveHorizontalExtent(applying: degree, on: ext)
        let expectedHeight = expectedWidth == ext.logicalWidth ? ext.logicalHeight : ext.logicalWidth
        _ = try await runner.run(binaryURL, arguments: args)
        for _ in 0..<5 {
            try await Task.sleep(nanoseconds: 300_000_000)
            if case .builtInFound(_, _, let afterCurrent, let afterExt?, let after) = try await load(),
               afterCurrent.matches(current), after.unsupportedReason == nil, after.connectionKey == setup.connectionKey,
               after.primaryUUID == setup.primaryUUID, after.builtInDegree == setup.builtInDegree,
               afterExt.degree == degree, afterExt.logicalWidth == expectedWidth, afterExt.logicalHeight == expectedHeight,
               afterExt.refreshHz == ext.refreshHz, afterExt.colorDepth == ext.colorDepth, afterExt.scaling == ext.scaling,
               observedPosition(external: afterExt, setup: after) == position,
               after.builtInY == 0, afterExt.originY == 0,
               (position.side == .right ? afterExt.originX == after.builtInX + after.builtInWidth : after.builtInX == afterExt.originX + afterExt.logicalWidth) { return }
        }
        throw DisplayServiceError.verification("The requested display arrangement was not observed. Check the displays and try again.")
    }

    private struct Screen { let uuid: String; let builtIn: Bool; let x: Int; let y: Int; let width: Int; let height: Int; let degree: Int }
    private struct Snapshot { let displays: [Screen]; let primaryUUID: String; let mirrored: Bool }

    private func displaySnapshot() throws -> Snapshot {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success else { throw DisplayServiceError.unsupported("Could not inspect connected displays.") }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { throw DisplayServiceError.unsupported("Could not inspect connected displays.") }
        ids = Array(ids.prefix(Int(count)))
        func uuid(_ id: CGDirectDisplayID) -> String? {
            guard let ref = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
            return CFUUIDCreateString(nil, ref) as String?
        }
        let active = ids.filter { CGDisplayIsActive($0) != 0 }
        let screens = active.compactMap { id -> Screen? in
            guard let idString = uuid(id) else { return nil }
            let rect = CGDisplayBounds(id)
            return Screen(uuid: idString, builtIn: CGDisplayIsBuiltin(id) != 0,
                          x: Int(rect.origin.x), y: Int(rect.origin.y), width: Int(rect.width), height: Int(rect.height), degree: Int(CGDisplayRotation(id)))
        }
        guard screens.count == active.count, let primary = uuid(CGMainDisplayID()) else {
            throw DisplayServiceError.unsupported("Could not identify the active displays.")
        }
        return Snapshot(displays: screens, primaryUUID: primary,
                        mirrored: ids.contains { CGDisplayIsInMirrorSet($0) != 0 || CGDisplayMirrorsDisplay($0) != kCGNullDirectDisplay })
    }
}
