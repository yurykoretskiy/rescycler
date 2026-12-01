import SwiftUI

@main
struct ResCyclerApp: App {

    @StateObject private var state: AppState = {
        if let svc = try? DisplayPlacerService() {
            return AppState(displayService: svc)
        }
        return AppState(displayService: FallbackService())
    }()

    var body: some Scene {
        MenuBarExtra {
            MenuBarDropdown(state: state)
        } label: {
            MenuBarLabel(state: state)
        }
        .menuBarExtraStyle(.window)

        Window("Preset Resolutions", id: "presets") {
            PresetEditorView(state: state)
        }
        .windowResizability(.contentSize)
    }
}

private struct FallbackService: DisplayService {
    func load() async throws -> DisplayState { .noBuiltInDisplay }
    func apply(_ mode: DisplayMode) async throws { throw DisplayServiceError.displayplacerMissing }
    func arrangeExternal(position: ArrangePosition, degree: Int) async throws {
        throw DisplayServiceError.displayplacerMissing
    }
}
