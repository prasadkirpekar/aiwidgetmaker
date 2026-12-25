import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public struct IconRegistryEntry: Codable, Equatable, Sendable {
    public var sf: String
    public var material: String
    public init(sf: String, material: String) {
        self.sf = sf
        self.material = material
    }
}

public enum IconRegistry {
    private static let map: [String: IconRegistryEntry] = {
        guard let url = Bundle.module.url(forResource: "icons", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: IconRegistryEntry].self, from: data) else {
            return [:]
        }
        return decoded
    }()

    public static var entries: [String: IconRegistryEntry] { map }
    public static var allNames: Set<String> { Set(map.keys) }

    public static func sfSymbol(for semanticName: String) -> String {
        let trimmed = semanticName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("sf:") {
            let direct = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !direct.isEmpty {
                #if canImport(UIKit)
                if UIImage(systemName: direct) != nil {
                    return direct
                }
                #else
                return direct
                #endif
            }
        }
        if let entry = map[trimmed] {
            return entry.sf
        }
        let lower = trimmed.lowercased()
        if let entry = map[lower] {
            return entry.sf
        }
        #if canImport(UIKit)
        if !trimmed.isEmpty, UIImage(systemName: trimmed) != nil {
            return trimmed
        }
        #endif
        return "questionmark.circle"
    }

    public static func materialSymbol(for semanticName: String) -> String? {
        map[semanticName]?.material
    }
}

public struct FontRegistryEntry: Codable, Equatable, Sendable {
    public var ios: String
    public var android: String
    public var web: String
    public var bundled: Bool
    public init(ios: String, android: String, web: String, bundled: Bool) {
        self.ios = ios
        self.android = android
        self.web = web
        self.bundled = bundled
    }
}

public enum FontToken: String, Codable, Sendable, CaseIterable {
    case system
    case rounded
    case serif
    case mono
    case geometric
    case humanist
    case grotesk
    case editorial
    case typewriter
    case engraved
    case elegant

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .rounded: return "Rounded"
        case .serif: return "Serif"
        case .mono: return "Mono"
        case .geometric: return "Futura"
        case .humanist: return "Avenir"
        case .grotesk: return "Helvetica"
        case .editorial: return "Georgia"
        case .typewriter: return "Typewriter"
        case .engraved: return "Copperplate"
        case .elegant: return "Optima"
        }
    }

    public func customFontName(bold: Bool) -> String? {
        switch self {
        case .system, .rounded, .serif, .mono: return nil
        case .geometric: return bold ? "Futura-Bold" : "Futura-Medium"
        case .humanist: return bold ? "AvenirNext-Bold" : "AvenirNext-Medium"
        case .grotesk: return bold ? "HelveticaNeue-Bold" : "HelveticaNeue"
        case .editorial: return bold ? "Georgia-Bold" : "Georgia"
        case .typewriter: return bold ? "AmericanTypewriter-Bold" : "AmericanTypewriter"
        case .engraved: return bold ? "Copperplate-Bold" : "Copperplate"
        case .elegant: return bold ? "Optima-Bold" : "Optima-Regular"
        }
    }

    public var swiftUIFontDesign: Font.Design {
        switch self {
        case .rounded: return .rounded
        case .serif: return .serif
        case .mono: return .monospaced
        default: return .default
        }
    }

    public func swiftUIFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let isBold = (weight == .bold || weight == .heavy || weight == .black || weight == .semibold)
        if let customName = customFontName(bold: isBold) {
            return .custom(customName, size: size)
        }
        return .system(size: size, weight: weight, design: swiftUIFontDesign)
    }
}

public enum FontRegistry {
    private static let map: [String: FontRegistryEntry] = {
        guard let url = Bundle.module.url(forResource: "fonts", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: FontRegistryEntry].self, from: data) else {
            return [:]
        }
        return decoded
    }()

    public static var entries: [String: FontRegistryEntry] { map }
    public static func entry(for token: FontToken) -> FontRegistryEntry? { map[token.rawValue] }
}
