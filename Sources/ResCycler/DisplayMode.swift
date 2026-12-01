import Foundation

struct DisplayMode: Codable, Hashable, Identifiable {
    let width: Int
    let height: Int
    let refreshHz: Int
    let scale: Double
    let modeIndex: Int?

    init(width: Int, height: Int, refreshHz: Int, scale: Double, modeIndex: Int? = nil) {
        self.width = width; self.height = height; self.refreshHz = refreshHz
        self.scale = scale; self.modeIndex = modeIndex
    }

    var id: String { "\(width)x\(height)@\(refreshHz)x\(scale)" }

    var isNotchAware: Bool {
        let ratio = Double(height) / Double(width)
        return abs(ratio - 0.650) < 0.003
    }

    func matches(_ other: DisplayMode) -> Bool {
        width == other.width
            && height == other.height
            && refreshHz == other.refreshHz
            && abs(scale - other.scale) < 0.001
    }

    var displayName: String { "\(width) × \(height)" }
}
