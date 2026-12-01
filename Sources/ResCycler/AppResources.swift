import Foundation

enum AppResources {
    // Older SwiftPM versions search beside the executable. A packaged macOS app
    // keeps its resource bundles in Contents/Resources.
    static let bundle: Bundle = {
        if let url = Bundle.main.url(forResource: "ResCycler_ResCycler", withExtension: "bundle"),
           let bundled = Bundle(url: url) {
            return bundled
        }
        return .module
    }()
}
