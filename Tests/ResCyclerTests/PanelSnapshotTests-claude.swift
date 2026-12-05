// #claude
// Renders the menu bar panel to PNG files in dark and light mode for a visual check.
// Runs only when RESCYCLER_SNAPSHOT_DIR is set; it never launches the app or touches displays.
import XCTest
import SwiftUI
import AppKit
@testable import ResCycler

@MainActor
final class PanelSnapshotTests: XCTestCase {
    func testRenderPanel() throws {
        guard let dir = ProcessInfo.processInfo.environment["RESCYCLER_SNAPSHOT_DIR"] else {
            throw XCTSkip("Set RESCYCLER_SNAPSHOT_DIR to render the panel")
        }
        _ = NSApplication.shared
        let mode = DisplayMode(width: 1470, height: 956, refreshHz: 60, scale: 2, modeIndex: 4)
        let big = DisplayMode(width: 2560, height: 1664, refreshHz: 60, scale: 1, modeIndex: 1)
        let ext = ExternalScreen(uuid: "EXT", logicalWidth: 900, logicalHeight: 1600, refreshHz: 60, scaling: false, originX: -900, originY: 0, degree: 270, modeIndex: 5, colorDepth: 8)
        let setup = DisplaySetup(builtInX: 0, builtInY: 0, builtInWidth: 1470, primaryUUID: "LAP", unsupportedReason: nil, connectionKey: "desk")
        let state = DisplayState.builtInFound(uuid: "LAP", modes: [big, mode], current: mode, external: ext, setup: setup)
        let store = PresetStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        store.presets = [big, mode]
        store.cycleShortcutEnabled = false
        let app = AppState(displayService: ArrangementStateTests.Fake(state), presetStore: store, startMonitoring: false)
        let tag = ProcessInfo.processInfo.environment["RESCYCLER_SNAPSHOT_TAG"] ?? "shot"
        // Backdrops: the grey the panel showed over a white window, and a dark one.
        let backdrops: [(String, NSColor)] = [("over-light-window", NSColor(white: 0.52, alpha: 1)), ("over-dark-window", NSColor(white: 0.16, alpha: 1))]
        for (appearanceName, appearance) in [("dark", NSAppearance.Name.darkAqua), ("light", NSAppearance.Name.aqua)] {
            for (bgName, bg) in backdrops {
                let exp = expectation(description: "refresh")
                Task { await app.refresh(); exp.fulfill() }
                wait(for: [exp], timeout: 5)
                let host = NSHostingView(rootView: MenuBarDropdown(state: app))
                host.appearance = NSAppearance(named: appearance)
                let size = host.fittingSize
                let container = NSView(frame: NSRect(origin: .zero, size: size))
                container.wantsLayer = true
                container.layer?.backgroundColor = bg.cgColor
                container.appearance = NSAppearance(named: appearance)
                host.frame = container.bounds
                container.addSubview(host)
                let window = NSWindow(contentRect: container.frame, styleMask: .borderless, backing: .buffered, defer: false)
                window.appearance = NSAppearance(named: appearance)
                window.contentView = container
                container.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.3))
                guard let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds) else { continue }
                container.cacheDisplay(in: container.bounds, to: rep)
                let url = URL(fileURLWithPath: dir).appendingPathComponent("\(tag)-\(appearanceName)-\(bgName).png")
                try rep.representation(using: .png, properties: [:])?.write(to: url)
            }
        }
    }
}
