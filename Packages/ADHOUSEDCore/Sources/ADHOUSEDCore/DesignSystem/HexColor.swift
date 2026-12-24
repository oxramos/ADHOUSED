import Foundation

/// Color arithmetic on sRGB hex strings, kept free of SwiftUI so contrast rules can be unit tested
/// and applied when theme palettes are built instead of on every render.
public struct HexColor: Hashable, Sendable {
    /// Channels in `0...1`.
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red.clampedToUnit
        self.green = green.clampedToUnit
        self.blue = blue.clampedToUnit
        self.alpha = alpha.clampedToUnit
    }

    /// Accepts `RGB`, `RRGGBB` and `AARRGGBB`, with or without `#`. Returns `nil` for anything else.
    public init?(_ string: String) {
        let digits = string.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard let value = UInt64(digits, radix: 16) else { return nil }
        func channel(_ shift: UInt64) -> Double { Double((value >> shift) & 0xFF) / 255 }
        func shortChannel(_ shift: UInt64) -> Double { Double(((value >> shift) & 0xF) * 17) / 255 }

        switch digits.count {
        case 3:
            self.init(red: shortChannel(8), green: shortChannel(4), blue: shortChannel(0))
        case 6:
            self.init(red: channel(16), green: channel(8), blue: channel(0))
        case 8:
            self.init(red: channel(16), green: channel(8), blue: channel(0), alpha: channel(24))
        default:
            return nil
        }
    }

    public var hexString: String {
        func byte(_ channel: Double) -> Int { Int((channel * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(red), byte(green), byte(blue))
    }

    /// WCAG relative luminance.
    public var luminance: Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// WCAG contrast ratio, `1...21`.
    public func contrast(with other: HexColor) -> Double {
        let lighter = max(luminance, other.luminance)
        let darker = min(luminance, other.luminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Linear blend in sRGB: `amount` 0 returns `self`, 1 returns `other`.
    public func mixed(with other: HexColor, amount: Double) -> HexColor {
        let t = amount.clampedToUnit
        return HexColor(
            red: red + (other.red - red) * t,
            green: green + (other.green - green) * t,
            blue: blue + (other.blue - blue) * t,
            alpha: alpha + (other.alpha - alpha) * t
        )
    }

    /// Nudges the color toward black or white, whichever suits `surfaces`, until it reads as text on all of them.
    public func readable(on surfaces: [HexColor], minimumContrast: Double = 4.5) -> HexColor {
        guard !surfaces.isEmpty else { return self }
        func worstContrast(_ color: HexColor) -> Double {
            surfaces.map { color.contrast(with: $0) }.min() ?? 21
        }
        guard worstContrast(self) < minimumContrast else { return self }

        let averageLuminance = surfaces.map(\.luminance).reduce(0, +) / Double(surfaces.count)
        let target: HexColor = averageLuminance > 0.18 ? .black : .white
        for step in 1...20 {
            let candidate = mixed(with: target, amount: Double(step) * 0.05)
            if worstContrast(candidate) >= minimumContrast { return candidate }
        }
        return target
    }

    public static let black = HexColor(red: 0, green: 0, blue: 0)
    public static let white = HexColor(red: 1, green: 1, blue: 1)
}

private extension Double {
    var clampedToUnit: Double { Swift.min(1, Swift.max(0, self)) }
}
