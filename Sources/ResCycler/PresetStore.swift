import Foundation
import Combine

enum MenuBarStyle: String, Codable { case icon, text }

final class PresetStore: ObservableObject {

    private let defaults: UserDefaults
    private enum Keys {
        static let presets = "presets.v1"
        static let menuBarStyle = "menuBarStyle.v1"
        static let launchAtLogin = "launchAtLogin.v1"
        static let externalArrangementV1 = "externalArrangement.v1"
        static let externalArrangementV2 = "externalArrangement.v2"
        static let autoRestore = "autoRestoreArrangement.v1"
        static let portraitDegree = "portraitDegree.v1"
        static let landscapeDegree = "landscapeDegree.v1"
        static let cycleShortcutEnabled = "cycleShortcutEnabled.v1"
    }

    @Published var presets: [DisplayMode] {
        didSet { persistPresets() }
    }

    @Published var menuBarStyle: MenuBarStyle {
        didSet { defaults.set(menuBarStyle.rawValue, forKey: Keys.menuBarStyle) }
    }

    @Published var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    @Published var externalArrangement: ArrangePosition? {
        didSet {
            if let value = externalArrangement { defaults.set(value.rawValue, forKey: Keys.externalArrangementV2) }
            else { defaults.removeObject(forKey: Keys.externalArrangementV2) }
        }
    }

    @Published var autoRestore: Bool {
        didSet { defaults.set(autoRestore, forKey: Keys.autoRestore) }
    }

    func rememberedDegree(for orientation: ArrangeOrientation) -> Int? {
        let key = orientation == .vertical ? Keys.portraitDegree : Keys.landscapeDegree
        return defaults.object(forKey: key) as? Int
    }

    func rememberDegree(_ degree: Int) {
        let key = (degree == 90 || degree == 270) ? Keys.portraitDegree : Keys.landscapeDegree
        defaults.set(degree, forKey: key)
    }

    @Published var cycleShortcutEnabled: Bool {
        didSet { defaults.set(cycleShortcutEnabled, forKey: Keys.cycleShortcutEnabled) }
    }

    /// Set by `init` when v1 prefs exist but v2 does not.
    /// `AppState.refresh()` consumes this to inherit the live screen orientation
    /// before writing the migrated v2 value, then calls `clearPendingMigration()`.
    private(set) var pendingMigrationSide: ArrangeSide?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let data = defaults.data(forKey: Keys.presets),
           let decoded = try? JSONDecoder().decode([DisplayMode].self, from: data) {
            self.presets = decoded
        } else {
            self.presets = []
        }

        if let raw = defaults.string(forKey: Keys.menuBarStyle),
           let style = MenuBarStyle(rawValue: raw) {
            self.menuBarStyle = style
        } else {
            self.menuBarStyle = .icon
        }

        self.launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        self.autoRestore = defaults.object(forKey: Keys.autoRestore) == nil ? true : defaults.bool(forKey: Keys.autoRestore)

        // Default to enabled when the key has never been set.
        if defaults.object(forKey: Keys.cycleShortcutEnabled) != nil {
            self.cycleShortcutEnabled = defaults.bool(forKey: Keys.cycleShortcutEnabled)
        } else {
            self.cycleShortcutEnabled = true
        }

        if let raw = defaults.string(forKey: Keys.externalArrangementV2),
           let position = ArrangePosition(rawValue: raw) {
            self.externalArrangement = position
            self.pendingMigrationSide = nil
        } else if let legacy = defaults.string(forKey: Keys.externalArrangementV1) {
            // Defer migration until AppState can read the live external orientation.
            // Placeholder is overwritten on first refresh; v1 key cleared then.
            self.externalArrangement = nil
            switch legacy {
            case "left":  self.pendingMigrationSide = .left
            case "right": self.pendingMigrationSide = .right
            default:      self.pendingMigrationSide = nil
            }
        } else {
            self.externalArrangement = nil
            self.pendingMigrationSide = nil
        }
    }

    func completeMigration(with position: ArrangePosition) {
        externalArrangement = position
        defaults.removeObject(forKey: Keys.externalArrangementV1)
        pendingMigrationSide = nil
    }

    func clearPendingMigration() {
        pendingMigrationSide = nil
    }

    func cycleNext(from current: DisplayMode) -> DisplayMode? {
        guard !presets.isEmpty else { return nil }
        if let i = presets.firstIndex(where: { $0.matches(current) }) {
            return presets[(i + 1) % presets.count]
        }
        return presets[0]
    }

    func reconcile(against supported: [DisplayMode]) {
        let reconciled = presets.filter { p in supported.contains { $0.matches(p) } }
        if reconciled.count != presets.count { presets = reconciled }
    }

    private func persistPresets() {
        if let data = try? JSONEncoder().encode(presets) {
            defaults.set(data, forKey: Keys.presets)
        }
    }
}
