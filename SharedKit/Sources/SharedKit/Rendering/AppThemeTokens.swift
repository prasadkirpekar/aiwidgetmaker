import SwiftUI

// LLD §9.1 — Design tokens. Daylight & Matte Clean Dark; zero neon. Min font 11pt, 44pt targets.
public extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

public enum AppearanceMode: String, Codable, Sendable, CaseIterable {
    case system, light, dark
    public var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
    /// "system" resolves dynamically to the current ColorScheme (LLD §11 ThemeResolutionTests).
    public func resolvedColorScheme(current: ColorScheme) -> ColorScheme {
        switch self {
        case .system: return current
        case .light: return .light
        case .dark: return .dark
        }
    }
    public func isDark(current: ColorScheme) -> Bool { resolvedColorScheme(current: current) == .dark }
}

public struct ThemePalette: Equatable, Sendable {
    public var background: Color
    public var surface: Color
    public var surface2: Color
    public var border: Color
    public var text: Color
    public var muted: Color
    public var accent: Color
    public var green: Color
    public var red: Color
    public var amber: Color

    public static let light = ThemePalette(
        background: Color(hex: 0xF7F8FA), surface: .white, surface2: Color(hex: 0xF1F5F9),
        border: Color(hex: 0xE5E7EB), text: Color(hex: 0x0F172A), muted: Color(hex: 0x64748B),
        accent: Color(hex: 0x2563EB), green: Color(hex: 0x16A34A), red: Color(hex: 0xDC2626), amber: Color(hex: 0xD97706))
    public static let dark = ThemePalette(
        background: Color(hex: 0x111318), surface: Color(hex: 0x1C1F26), surface2: Color(hex: 0x252932),
        border: Color.white.opacity(0.08), text: Color(hex: 0xF8FAFC), muted: Color(hex: 0x94A3B8),
        accent: Color(hex: 0x3B82F6), green: Color(hex: 0x22C55E), red: Color(hex: 0xF87171), amber: Color(hex: 0xFBBF24))

    public static func palette(for scheme: ColorScheme) -> ThemePalette { scheme == .dark ? dark : light }
}

/// Locked brand surfaces — identical identity across Light & Dark (LLD §9.1).
public enum BrandSurface {
    public static let cobalt = Color(hex: 0x1D4ED8)
    public static let cobaltDark = Color(hex: 0x172554)
    public static let berry = Color(hex: 0x9F1239)
    public static let berryDark = Color(hex: 0x4C0519)
    public static let lime = Color(hex: 0xD9F99D)
    public static let limeInk = Color(hex: 0x1A2E05)
    public static let limeDarkSurface = Color(hex: 0x1A2E05)

    public static func colors(theme: WidgetSurfaceTheme, dark: Bool, tinted: Bool) -> (background: Color, ink: Color) {
        if tinted { return (Color(hex: 0x2563EB).opacity(0.16), Color.primary) }
        switch theme {
        case .cobalt: return (dark ? cobaltDark : cobalt, .white)
        case .berry: return (dark ? berryDark : berry, .white)
        case .lime: return dark ? (limeDarkSurface, lime) : (lime, limeInk)
        case .adaptive:
            return dark ? (Color(hex: 0x1C1F26), Color(hex: 0xF8FAFC)) : (.white, Color(hex: 0x0F172A))
        case .obsidian:
            return (dark ? Color(hex: 0x0B0D12) : Color(hex: 0x11131A), .white)
        case .slate:
            return (dark ? Color(hex: 0x0F172A) : Color(hex: 0x1E293B), .white)
        case .cream:
            return dark ? (Color(hex: 0x1F1C18), Color(hex: 0xFAF5EE)) : (Color(hex: 0xFDF8F0), Color(hex: 0x1C1917))
        case .teal: return (dark ? Color(hex: 0x042F2E) : Color(hex: 0x0F766E), .white)
        case .sky: return (dark ? Color(hex: 0x082F49) : Color(hex: 0x0284C7), .white)
        case .amber: return (dark ? Color(hex: 0x451A03) : Color(hex: 0x92400E), .white)
        case .plum: return (dark ? Color(hex: 0x2E1065) : Color(hex: 0x6D28D9), .white)
        case .emerald: return (dark ? Color(hex: 0x052E16) : Color(hex: 0x15803D), .white)
        }
    }

    public static func isLightCanvas(theme: WidgetSurfaceTheme, dark: Bool) -> Bool {
        switch theme {
        case .adaptive, .cream, .lime: return !dark
        default: return false
        }
    }

    public static func backgroundGradient(
        theme: WidgetSurfaceTheme,
        gradientTo: WidgetSurfaceTheme?,
        dark: Bool,
        tinted: Bool
    ) -> LinearGradient {
        let start = colors(theme: theme, dark: dark, tinted: tinted).background
        let end = (!tinted ? gradientTo.map { colors(theme: $0, dark: dark, tinted: false).background } : nil) ?? start
        return LinearGradient(colors: [start, end], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    public static func colorFromHex(_ raw: String) -> Color? {
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard clean.count == 6, let val = UInt32(clean, radix: 16) else { return nil }
        return Color(hex: val)
    }

    public static func hexIsLight(_ raw: String) -> Bool {
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard clean.count == 6, let val = UInt32(clean, radix: 16) else { return false }
        let r = Double((val >> 16) & 0xFF) / 255.0
        let g = Double((val >> 8) & 0xFF) / 255.0
        let b = Double(val & 0xFF) / 255.0
        return (0.299 * r + 0.587 * g + 0.114 * b) > 0.58
    }

    public static func tokenColor(
        _ token: ColorToken,
        on theme: WidgetSurfaceTheme,
        dark: Bool,
        accent: ColorToken? = nil
    ) -> Color {
        let surface = colors(theme: theme, dark: dark, tinted: false)
        let light = isLightCanvas(theme: theme, dark: dark)
        switch token {
        case .hex(let raw):
            return colorFromHex(raw) ?? surface.ink
        case .ink: return surface.ink
        case .muted: return surface.ink.opacity(0.72)
        case .accent:
            if let accent, accent != .accent {
                return tokenColor(accent, on: theme, dark: dark, accent: nil)
            }
            return light ? Color(hex: 0x2563EB) : surface.ink
        case .blue:   return light ? Color(hex: 0x2563EB) : Color(hex: 0x60A5FA)
        case .indigo: return light ? Color(hex: 0x4F46E5) : Color(hex: 0x818CF8)
        case .purple: return light ? Color(hex: 0x7C3AED) : Color(hex: 0xC084FC)
        case .pink:   return light ? Color(hex: 0xDB2777) : Color(hex: 0xF472B6)
        case .coral:  return light ? Color(hex: 0xE11D48) : Color(hex: 0xFB7185)
        case .red:    return light ? Color(hex: 0xDC2626) : Color(hex: 0xF87171)
        case .orange: return light ? Color(hex: 0xEA580C) : Color(hex: 0xFB923C)
        case .amber:  return light ? Color(hex: 0xD97706) : Color(hex: 0xFBBF24)
        case .yellow: return light ? Color(hex: 0xCA8A04) : Color(hex: 0xFACC15)
        case .lime:   return light ? Color(hex: 0x65A30D) : Color(hex: 0xD9F99D)
        case .green:  return light ? Color(hex: 0x16A34A) : Color(hex: 0x4ADE80)
        case .mint:   return light ? Color(hex: 0x059669) : Color(hex: 0x34D399)
        case .teal:   return light ? Color(hex: 0x0D9488) : Color(hex: 0x2DD4BF)
        case .cyan:
            if theme == .cobalt || theme == .sky { return Color(hex: 0xBAE6FD) }
            return light ? Color(hex: 0x0284C7) : Color(hex: 0x38BDF8)
        }
    }

    public static func tokenSurface(
        _ token: ColorToken,
        on theme: WidgetSurfaceTheme,
        dark: Bool,
        accent: ColorToken? = nil
    ) -> Color {
        let light = isLightCanvas(theme: theme, dark: dark)
        return tokenColor(token, on: theme, dark: dark, accent: accent).opacity(light ? 0.13 : 0.22)
    }

    public static func contrastingInk(for buttonToken: ColorToken, isLightCanvas: Bool) -> Color {
        switch buttonToken {
        case .hex(let raw):
            return hexIsLight(raw) ? Color(hex: 0x0F172A) : .white
        case .yellow, .lime, .mint, .cyan, .amber:
            return isLightCanvas && (buttonToken == .mint || buttonToken == .cyan || buttonToken == .amber)
                ? .white
                : Color(hex: 0x0F172A)
        default:
            return isLightCanvas ? .white : Color(hex: 0x0F172A)
        }
    }
}

public enum WidgetSurfaceMode: String, Sendable, CaseIterable {
    case `default`, light, dark, tinted
    public var label: String {
        switch self {
        case .default: return "Auto"
        case .light: return "Light"
        case .dark: return "Dark"
        case .tinted: return "Tinted"
        }
    }

    public func resolvesDark(for colorScheme: ColorScheme) -> Bool {
        switch self {
        case .default, .tinted: return colorScheme == .dark
        case .light: return false
        case .dark: return true
        }
    }
}

public enum WidgetFamilySize: String, Codable, Sendable, CaseIterable {
    case small, medium, large
    public var label: String { rawValue.capitalized }
}
