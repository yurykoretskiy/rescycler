import SwiftUI
import AppKit
import KeyboardShortcuts

private typealias LocalState<Value> = SwiftUI.State<Value>

// MARK: - Menu bar label

struct MenuBarLabel: View {
    @ObservedObject var state: AppState

    var body: some View {
        switch state.displayState {
        case .noBuiltInDisplay:
            Image(systemName: "display.slash")
        case .builtInFound(_, _, let current, _, _):
            switch state.presetStore.menuBarStyle {
            case .icon: MenuBarIcon.image.map { Image(nsImage: $0).renderingMode(.template) } ?? Image(systemName: "display")
            case .text: Text(verbatim: "\(current.width)×\(current.height)").monospacedDigit()
            }
        }
    }
}

/// ResCycler's own menu bar glyph (Assets/menu-bar-icon/MenuBarIcon.svg → Resources/MenuBarIcon.pdf).
/// A macOS template image: black shapes with opacity only. The system paints it white on dark
/// menu bars, black on light ones, and inverts it when the menu is open, like the system icons.
enum MenuBarIcon {
    static let image: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "MenuBarIcon", withExtension: "pdf"),
              let img = NSImage(contentsOf: url) else { return nil }
        img.size = NSSize(width: 18, height: 18)
        img.isTemplate = true
        return img
    }()
}

// MARK: - Menu bar dropdown

struct MenuBarDropdown: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow
    @LocalState private var conflictWarning: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if case .noBuiltInDisplay = state.displayState {
                Label("No built-in display detected.", systemImage: "display.slash")
                    .font(.subheadline).foregroundStyle(.secondary)
                Divider()
            }
            if let message = state.errorMessage {
                Text(message).font(.caption).foregroundStyle(.red)
            }
            if case .builtInFound(_, _, _, _, let setup) = state.displayState,
               let reason = setup.unsupportedReason {
                Text(reason).font(.caption).foregroundStyle(.secondary)
            }
            presetList
            Divider()
            shortcutRow
            Divider()
            externalArrangementRow
            settingsRows
            HStack {
                Toggle("Launch at login", isOn: Binding(
                    get: { state.presetStore.launchAtLogin },
                    set: { newValue in
                        LaunchAtLoginService.setEnabled(newValue)
                        state.presetStore.launchAtLogin = newValue
                    }
                ))
                .toggleStyle(.checkbox)
                Spacer()
                Button("Quit ResCycler") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(width: 280)
        // Solid window color instead of the see-through panel material: over a light window
        // the material turned mid-grey in dark mode and white text lost its contrast. #claude
        .background(Color(nsColor: .windowBackgroundColor))
        .task { runConflictCheck(KeyboardShortcuts.getShortcut(for: .cycleResolution)) }
    }

    @ViewBuilder private var externalArrangementRow: some View {
        if case .builtInFound(_, _, _, let ext?, let setup) = state.displayState {
            VStack(alignment: .leading, spacing: 6) {
                Text("External display").font(.caption).foregroundStyle(.secondary)
                ArrangementCrossPicker(
                    active: observedPosition(external: ext, setup: setup),
                    onSelect: { position in Task { await state.applyArrangement(position) } }
                )
                .frame(maxWidth: .infinity)
                .help("External display ID: \(ext.uuid)")
                Toggle("Restore arrangement automatically", isOn: $state.presetStore.autoRestore)
                    .toggleStyle(.checkbox).font(.caption)
            }
            Divider()
        }
    }

    @ViewBuilder private var presetList: some View {
        let current = state.displayState.currentMode
        ForEach(state.presetStore.presets) { mode in
            Button {
                Task { await state.apply(mode) }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: (current.map { mode.matches($0) } ?? false) ? "largecircle.fill.circle" : "circle")
                        .foregroundStyle(.tint)
                    Text(mode.displayName).monospacedDigit()
                    Spacer()
                }
            }
            .buttonStyle(.plain)
        }
        Button("Edit preset list…") { openPresetEditor() }
            .buttonStyle(.plain)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private var shortcutRow: some View {
        let enabled = state.presetStore.cycleShortcutEnabled
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Button {
                    state.presetStore.cycleShortcutEnabled.toggle()
                } label: {
                    Image(systemName: enabled ? "checkmark.square.fill" : "square")
                        .foregroundStyle(enabled ? Color.accentColor : .secondary)
                }
                .buttonStyle(.plain)
                .help(enabled ? "Disable the cycle shortcut" : "Enable the cycle shortcut")

                Text("Cycle shortcut").font(.caption)
                Spacer()
                KeyboardShortcuts.Recorder(for: .cycleResolution, onChange: runConflictCheck)
                    .frame(width: 140)
                    .disabled(!enabled)
            }
            // One level of dimming when off; dimming twice made the row unreadable. #claude
            .foregroundStyle(.secondary)
            .opacity(enabled ? 1.0 : 0.6)
            if enabled, let warning = conflictWarning {
                Text(warning).font(.caption).foregroundStyle(.red)
            }
        }
    }

    @ViewBuilder private var settingsRows: some View {
        HStack {
            Text("Menu bar").font(.caption).foregroundStyle(.secondary)
            Spacer()
            Picker("", selection: $state.presetStore.menuBarStyle) {
                Text("Icon").tag(MenuBarStyle.icon)
                Text("Resolution").tag(MenuBarStyle.text)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 160)
        }
    }

    private func openPresetEditor() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: "presets")
    }

    private func runConflictCheck(_ shortcut: KeyboardShortcuts.Shortcut?) {
        guard let shortcut, let key = shortcut.key else {
            conflictWarning = nil
            return
        }
        let combo = KeyCombo(
            keyCode: Int(key.rawValue),
            modifiers: NSEvent.ModifierFlags(rawValue: UInt(shortcut.modifiers.rawValue))
        )
        let conflicts = ShortcutConflictChecker.live().check(combo)
        if conflicts.isEmpty {
            conflictWarning = nil
        } else {
            conflictWarning = conflicts.map { c in
                switch c.source {
                case .macOS(let l): return "Conflicts with macOS: \(l)"
                case .chrome(let a): return "Conflicts with Chrome: \(a)"
                }
            }.joined(separator: " · ")
        }
    }
}

// MARK: - Arrangement cross picker

struct ArrangementCrossPicker: View {
    let active: ArrangePosition?
    let onSelect: (ArrangePosition) -> Void

    var body: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                cornerButton(.leftVertical)
                Color.clear.frame(width: 1, height: 1)
                cornerButton(.rightVertical)
            }
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                laptopAnchor
                Color.clear.frame(width: 1, height: 1)
            }
            GridRow {
                cornerButton(.leftHorizontal)
                Color.clear.frame(width: 1, height: 1)
                cornerButton(.rightHorizontal)
            }
        }
    }

    private var laptopAnchor: some View {
        Image(systemName: "laptopcomputer")
            .font(.system(size: 28, weight: .regular))
            .foregroundStyle(.primary)
            .frame(width: 50, height: 36)
            .accessibilityHidden(true)
    }

    private func cornerButton(_ position: ArrangePosition) -> some View {
        Button {
            onSelect(position)
        } label: {
            cornerIcon(for: position)
                .frame(width: 44, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(position == active ? Color.accentColor.opacity(0.18) : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(position == active ? Color.accentColor : Color.secondary.opacity(0.35),
                                lineWidth: position == active ? 1.5 : 1)
                )
        }
        .buttonStyle(.plain)
        .help(tooltip(for: position))
    }

    private func cornerIcon(for position: ArrangePosition) -> some View {
        let active = (position == self.active)
        let symbol = position.orientation == .vertical ? "display" : "display"
        let rotation: Double = position.orientation == .vertical ? 90 : 0
        return Image(systemName: symbol)
            .font(.system(size: 18, weight: active ? .semibold : .regular))
            .rotationEffect(.degrees(rotation))
            .foregroundStyle(active ? Color.accentColor : .secondary)
    }

    private func tooltip(for position: ArrangePosition) -> String {
        let side = position.side == .left ? "left" : "right"
        let orient = position.orientation == .vertical ? "portrait" : "landscape"
        return "Place external on the \(side) in \(orient)"
    }
}

// MARK: - Preset editor

struct PresetEditorView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preset Resolutions").font(.title2.bold())
            Text("Tick the ones you want in your cycle. Drag ticked rows to reorder.")
                .foregroundStyle(.secondary)

            if case .builtInFound(_, let modes, _, _, _) = state.displayState {
                List {
                    Section(header: Text("In cycle (cycle runs top → bottom)").font(.caption)) {
                        ForEach(state.presetStore.presets) { mode in
                            modeRow(mode, checked: true)
                        }
                        .onMove(perform: moveTicked)
                    }
                    Section(header: Text("Available").font(.caption)) {
                        ForEach(untickedModes(all: modes)) { mode in
                            modeRow(mode, checked: false)
                        }
                    }
                }
                .listStyle(.inset)
                .frame(minHeight: 420)

                if state.presetStore.presets.count < 2 {
                    Text("Tick at least 2 resolutions to enable cycling.")
                        .font(.footnote).foregroundStyle(.red)
                }
            } else {
                Text("No built-in display detected.").foregroundStyle(.secondary)
            }

            legend
        }
        .padding(16)
        .frame(minWidth: 520, minHeight: 560)
        .onDisappear {
            // Return to accessory mode so the Dock icon hides again after the editor closes.
            NSApp.setActivationPolicy(.accessory)
        }
    }

    private func modeRow(_ mode: DisplayMode, checked: Bool) -> some View {
        HStack(spacing: 10) {
            Toggle("", isOn: Binding(
                get: { checked },
                set: { newChecked in toggle(mode, checked: newChecked) }
            ))
            .labelsHidden()
            Text(mode.displayName).monospacedDigit().frame(width: 110, alignment: .leading)
            Image(systemName: mode.isNotchAware ? "square.fill" : "rectangle.bottomthird.inset.filled")
                .foregroundStyle(mode.isNotchAware ? .primary : .secondary)
            Text(mode.isNotchAware ? "full" : "below notch")
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("full display — content extends around the notch", systemImage: "square.fill").font(.caption)
            Label("below notch — black bar at top, no content there", systemImage: "rectangle.bottomthird.inset.filled").font(.caption)
        }
        .foregroundStyle(.secondary)
    }

    private func untickedModes(all: [DisplayMode]) -> [DisplayMode] {
        let tickedIDs = Set(state.presetStore.presets.map(\.id))
        return all
            .filter { !tickedIDs.contains($0.id) }
            .sorted { ($0.width, $0.height) > ($1.width, $1.height) }
    }

    private func toggle(_ mode: DisplayMode, checked: Bool) {
        if checked {
            if !state.presetStore.presets.contains(where: { $0.matches(mode) }) {
                state.presetStore.presets.append(mode)
            }
        } else {
            state.presetStore.presets.removeAll { $0.matches(mode) }
        }
    }

    private func moveTicked(from source: IndexSet, to dest: Int) {
        var working = state.presetStore.presets
        working.move(fromOffsets: source, toOffset: dest)
        state.presetStore.presets = working
    }
}

// MARK: - helpers

extension DisplayState {
    var currentMode: DisplayMode? {
        if case .builtInFound(_, _, let m, _, _) = self { return m }
        return nil
    }
}
