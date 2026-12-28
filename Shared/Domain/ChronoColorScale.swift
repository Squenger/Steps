import SwiftUI

public struct RGBColor: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}

public enum ChronoColorScale {
    public static let background = Color(red: 17.0 / 255.0, green: 17.0 / 255.0, blue: 19.0 / 255.0)
    public static let surface = Color(red: 24.0 / 255.0, green: 24.0 / 255.0, blue: 27.0 / 255.0)
    public static let surfaceElevated = Color(red: 31.0 / 255.0, green: 31.0 / 255.0, blue: 35.0 / 255.0)
    public static let hairline = Color.white.opacity(0.08)

    public static let primaryText = Color(red: 245.0 / 255.0, green: 245.0 / 255.0, blue: 247.0 / 255.0)
    public static let secondaryText = Color(red: 154.0 / 255.0, green: 154.0 / 255.0, blue: 161.0 / 255.0)
    public static let tertiaryText = Color(red: 99.0 / 255.0, green: 99.0 / 255.0, blue: 105.0 / 255.0)

    public static let goldLight = Color(red: 242.0 / 255.0, green: 210.0 / 255.0, blue: 114.0 / 255.0)
    public static let goldMid = Color(red: 200.0 / 255.0, green: 155.0 / 255.0, blue: 43.0 / 255.0)
    public static let goldDark = Color(red: 184.0 / 255.0, green: 135.0 / 255.0, blue: 27.0 / 255.0)
    public static let goldAccent = Color(red: 232.0 / 255.0, green: 197.0 / 255.0, blue: 90.0 / 255.0)

    public static var goldGradient: LinearGradient {
        LinearGradient(
            colors: [goldMid, goldLight, goldDark],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static func progressHue(for mainRatio: Double) -> Double {
        let t = mainRatio.isFinite ? min(max(mainRatio, 0.0), 1.0) : 0.0
        if t < 0.55 {
            return 6.0 + (t / 0.55) * 32.0
        }
        return 38.0 + ((t - 0.55) / 0.45) * 107.0
    }

    public static func progressRGB(for mainRatio: Double) -> RGBColor {
        let h = progressHue(for: mainRatio) / 360.0
        let s = 0.78
        let l = 0.49
        let c = (1.0 - abs(2.0 * l - 1.0)) * s
        let hPrime = h * 6.0
        let x = c * (1.0 - abs(hPrime.truncatingRemainder(dividingBy: 2.0) - 1.0))
        let m = l - c / 2.0

        let r1: Double
        let g1: Double
        let b1: Double
        switch hPrime {
        case 0..<1:
            (r1, g1, b1) = (c, x, 0.0)
        case 1..<2:
            (r1, g1, b1) = (x, c, 0.0)
        case 2..<3:
            (r1, g1, b1) = (0.0, c, x)
        case 3..<4:
            (r1, g1, b1) = (0.0, x, c)
        case 4..<5:
            (r1, g1, b1) = (x, 0.0, c)
        default:
            (r1, g1, b1) = (c, 0.0, x)
        }

        return RGBColor(red: r1 + m, green: g1 + m, blue: b1 + m)
    }

    public static func progressColor(for mainRatio: Double) -> Color {
        let rgb = progressRGB(for: mainRatio)
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    // ASCII space keeps formatting identical across iOS locales and unit tests.
    public static func formatSteps(_ steps: Int) -> String {
        let sign = steps < 0 ? "-" : ""
        let digits = Array(String(steps.magnitude))
        var result = ""
        result.reserveCapacity(digits.count + digits.count / 3 + sign.count)
        for (index, ch) in digits.enumerated() {
            if index > 0 && (digits.count - index) % 3 == 0 {
                result.append(" ")
            }
            result.append(ch)
        }
        return sign + result
    }
}
