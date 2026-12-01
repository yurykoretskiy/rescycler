import Foundation
import AppKit

struct SymbolicHotKey{
    let id: Int
    let keyCode: Int
    let modifiers: NSEvent.ModifierFlags
}

enum SymbolicHotKeys {

    static func loadEnabledFromUserDefaults() -> [SymbolicHotKey] {
        let path = ("~/Library/Preferences/com.apple.symbolichotkeys.plist" as NSString).expandingTildeInPath
        return (try? loadEnabled(fromPlistAt: path)) ?? []
    }

    static func loadEnabled(fromPlistAt path: String) throws -> [SymbolicHotKey] {
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        guard let root = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let keys = root["AppleSymbolicHotKeys"] as? [String: Any] else {
            return []
        }
        var result: [SymbolicHotKey] = []
        for (idStr, raw) in keys {
            guard let id = Int(idStr),
                  let entry = raw as? [String: Any],
                  let enabled = entry["enabled"] as? Bool, enabled,
                  let value = entry["value"] as? [String: Any],
                  let params = value["parameters"] as? [Int],
                  params.count >= 3 else { continue }
            let keyCode = params[1]
            let modsRaw = UInt(params[2])
            let mods = NSEvent.ModifierFlags(rawValue: modsRaw).intersection(.deviceIndependentFlagsMask)
            result.append(SymbolicHotKey(id: id, keyCode: keyCode, modifiers: mods))
        }
        return result
    }

    private static let labels: [Int: String] = {
        guard let url = AppResources.bundle.url(forResource: "symbolic-hotkey-labels", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        var out: [Int: String] = [:]
        for (k, v) in raw { if let i = Int(k) { out[i] = v } }
        return out
    }()

    static func label(forID id: Int) -> String {
        labels[id] ?? "System shortcut #\(id)"
    }
}

struct ChromeShortcut: Decodable {
    let name: String
    let keyCode: Int
    let modifiers: NSEvent.ModifierFlags

    private enum CodingKeys: String, CodingKey { case name, keyCode, modifiers }

    init(name: String, keyCode: Int, modifiers: NSEvent.ModifierFlags) {
        self.name = name; self.keyCode = keyCode; self.modifiers = modifiers
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        keyCode = try c.decode(Int.self, forKey: .keyCode)
        let raw = try c.decode([String].self, forKey: .modifiers)
        var flags: NSEvent.ModifierFlags = []
        for s in raw {
            switch s {
            case "command": flags.insert(.command)
            case "shift":   flags.insert(.shift)
            case "option":  flags.insert(.option)
            case "control": flags.insert(.control)
            default: break
            }
        }
        self.modifiers = flags
    }

    static func loadBundled() -> [ChromeShortcut] {
        guard let url = AppResources.bundle.url(forResource: "chrome-shortcuts", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([ChromeShortcut].self, from: data) else {
            return []
        }
        return list
    }
}

struct KeyCombo{
    let keyCode: Int
    let modifiers: NSEvent.ModifierFlags
}

struct ShortcutConflict: Equatable {
    enum Source: Equatable {
        case macOS(label: String)
        case chrome(action: String)
    }
    let source: Source
}

struct ShortcutConflictChecker {
    let systemHotKeys: [SymbolicHotKey]
    let chromeShortcuts: [ChromeShortcut]

    static func live() -> ShortcutConflictChecker {
        ShortcutConflictChecker(
            systemHotKeys: SymbolicHotKeys.loadEnabledFromUserDefaults(),
            chromeShortcuts: ChromeShortcut.loadBundled()
        )
    }

    func check(_ combo: KeyCombo) -> [ShortcutConflict] {
        var out: [ShortcutConflict] = []
        let mods = combo.modifiers.intersection(.deviceIndependentFlagsMask)
        for hk in systemHotKeys where hk.keyCode == combo.keyCode && hk.modifiers == mods {
            out.append(.init(source: .macOS(label: SymbolicHotKeys.label(forID: hk.id))))
        }
        for ch in chromeShortcuts where ch.keyCode == combo.keyCode && ch.modifiers == mods {
            out.append(.init(source: .chrome(action: ch.name)))
        }
        return out
    }
}
