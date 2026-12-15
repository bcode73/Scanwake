import SwiftUI

/// RoastAlarm industrial-emergency design system.
/// Pitch black, stark white, hazard orange/red, bold monospaced clock type.
enum Theme {

    // MARK: Palette
    static let background   = Color(hex: 0x000000)
    static let surface      = Color(hex: 0x0D0D0D)
    static let surfaceHigh  = Color(hex: 0x1A1A1A)
    static let stroke       = Color(hex: 0x262626)

    static let textPrimary  = Color(hex: 0xFFFFFF)
    static let textSecondary = Color(hex: 0x8A8A8A)

    static let hazard       = Color(hex: 0xFF3B00)   // high-visibility orange/red
    static let hazardDeep   = Color(hex: 0x8F1C00)
    static let hazardWash   = Color(hex: 0xFF3B00)
    static let success      = Color(hex: 0x2BE06A)
    static let caution      = Color(hex: 0xFFD400)

    // MARK: Type
    /// Monospaced digit clock face.
    static func clock(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .rounded).monospacedDigit()
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func display(_ size: CGFloat, weight: Font.Weight = .black) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    // MARK: Metrics
    static let corner: CGFloat = 18
    static let spacing: CGFloat = 16
}

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
