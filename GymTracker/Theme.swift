import SwiftUI

/// Colors from the black & white design.
enum AppColors {
    static let bg = Color(white: 0.04)
    static let surface = Color(white: 0.08)
    static let surfaceHigh = Color(white: 0.10)
    static let border = Color(white: 0.16)
    static let text = Color.white
    static let muted = Color(white: 0.56)

    /// Heatmap levels: rest, light, medium, heavy.
    static let heat = [Color(white: 0.15), Color(white: 0.33), Color(white: 0.60), Color.white]
}

extension Font {
    /// SF Mono, for numbers, dates and small labels.
    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}
