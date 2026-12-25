import Foundation

// Widget Engine v2 canonical Codable spec (format == 2).
// Kept strictly in sync with BackendProxy/src/engine/schema/*.ts via shared fixtures.

public enum RelativeDateStyle: String, Codable, Sendable { case relative, timer, offset }
public enum ImageContentMode: String, Codable, Sendable { case fill, fit }
public enum GaugeDisplayStyle: String, Codable, Sendable { case arc, linear }
public enum StackAlign: String, Codable, Sendable { case leading, center, trailing }

public enum WidgetRefreshCadence: String, Codable, Sendable {
    case fifteenMin = "15min"
    case thirtyMin = "30min"
    case hourly = "hourly"
    case daily = "daily"
    case manual = "manual"
}

public enum WidgetSurfaceTheme: String, Codable, Sendable, CaseIterable {
    case adaptive, obsidian, slate, cream, cobalt, berry, lime, teal, sky, amber, plum, emerald
}

public enum TypographyScale: String, Codable, Sendable { case normal, large }

public enum GradientDirectionToken: String, Codable, Sendable, CaseIterable {
    case vertical, diagonal, horizontal, radial
    public var displayName: String {
        switch self {
        case .vertical: return "Vertical"
        case .diagonal: return "Diagonal"
        case .horizontal: return "Side"
        case .radial: return "Radial"
        }
    }
}

public enum WidgetBorderStyle: String, Codable, Sendable, CaseIterable {
    case none, thin, bold, inset, glow
    public var displayName: String {
        switch self {
        case .none: return "None"
        case .thin: return "Thin"
        case .bold: return "Bold"
        case .inset: return "Inset"
        case .glow: return "Glow"
        }
    }
}

public enum BackgroundPatternToken: String, Codable, Sendable, CaseIterable {
    case none, dots, grid, stripes
    public var displayName: String {
        switch self {
        case .none: return "None"
        case .dots: return "Dots"
        case .grid: return "Grid"
        case .stripes: return "Stripes"
        }
    }
}

public enum TextStyleToken: String, Codable, Sendable {
    case caption, kicker, body, headline, metric
    public var pointSize: Double {
        switch self {
        case .caption: return 11
        case .kicker: return 12
        case .body: return 13
        case .headline: return 20
        case .metric: return 30
        }
    }
}

public enum ColorToken: Codable, Equatable, Hashable, Sendable, CaseIterable {
    case ink, muted, accent, blue, indigo, purple, pink, coral, red, orange, amber, yellow, lime, green, mint, teal, cyan
    case hex(String)

    public static var allCases: [ColorToken] {
        [.ink, .muted, .accent, .blue, .indigo, .purple, .pink, .coral, .red, .orange, .amber, .yellow, .lime, .green, .mint, .teal, .cyan]
    }

    public var rawValue: String {
        switch self {
        case .ink: return "ink"
        case .muted: return "muted"
        case .accent: return "accent"
        case .blue: return "blue"
        case .indigo: return "indigo"
        case .purple: return "purple"
        case .pink: return "pink"
        case .coral: return "coral"
        case .red: return "red"
        case .orange: return "orange"
        case .amber: return "amber"
        case .yellow: return "yellow"
        case .lime: return "lime"
        case .green: return "green"
        case .mint: return "mint"
        case .teal: return "teal"
        case .cyan: return "cyan"
        case .hex(let h): return h
        }
    }

    public init?(rawValue: String) {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        switch trimmed.lowercased() {
        case "ink": self = .ink
        case "muted": self = .muted
        case "accent": self = .accent
        case "blue": self = .blue
        case "indigo": self = .indigo
        case "purple": self = .purple
        case "pink": self = .pink
        case "coral": self = .coral
        case "red": self = .red
        case "orange": self = .orange
        case "amber": self = .amber
        case "yellow": self = .yellow
        case "lime": self = .lime
        case "green": self = .green
        case "mint": self = .mint
        case "teal": self = .teal
        case "cyan": self = .cyan
        default:
            if let norm = CustomPalette.normalizeHex(trimmed) {
                self = .hex(norm)
            } else {
                return nil
            }
        }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let raw = try c.decode(String.self)
        guard let parsed = ColorToken(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid color token or hex: \(raw)")
        }
        self = parsed
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
}

public enum ZStackAnchor: String, Codable, Equatable, Sendable {
    case topLeading, top, topTrailing
    case leading, center, trailing
    case bottomLeading, bottom, bottomTrailing
}

public enum FontWeightToken: String, Codable, Equatable, Sendable {
    case regular, medium, semibold, bold, heavy, black
}

public enum ShapeKindToken: String, Codable, Equatable, Sendable {
    case rect, roundedRect, circle, capsule, ellipse, ring
}

public enum NumOperand: Codable, Equatable, Sendable, ExpressibleByStringLiteral, ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral {
    case key(String)
    case literal(Double)

    public init(stringLiteral value: String) { self = .key(value) }
    public init(integerLiteral value: Int) { self = .literal(Double(value)) }
    public init(floatLiteral value: Double) { self = .literal(value) }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let n = try? c.decode(Double.self) {
            self = .literal(n == 0 ? 0 : n)
        } else if let k = try? c.decode(String.self) {
            self = .key(k)
        } else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid NumOperand (expected key or number)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .key(let k): try c.encode(k)
        case .literal(let n): try c.encode(n == 0 ? 0 : n)
        }
    }
}

public enum ButtonTone: String, Codable, Sendable {
    case whitePill, primary, subtle, undoPill
}

public struct CustomPalette: Codable, Equatable, Sendable {
    public var bg: String?
    public var bgEnd: String?
    public var bgStops: [String]?
    public var bgAngle: Double?
    public var ink: String?
    public var accent: String?

    public init(
        bg: String? = nil,
        bgEnd: String? = nil,
        bgStops: [String]? = nil,
        bgAngle: Double? = nil,
        ink: String? = nil,
        accent: String? = nil
    ) {
        self.bg = Self.normalizeHex(bg)
        self.bgEnd = Self.normalizeHex(bgEnd)
        let normStops = bgStops?.compactMap(Self.normalizeHex)
        self.bgStops = (normStops?.count ?? 0) >= 2 ? normStops : nil
        self.bgAngle = bgAngle
        self.ink = Self.normalizeHex(ink)
        self.accent = Self.normalizeHex(accent)
    }

    public var isEmpty: Bool {
        bg == nil && bgEnd == nil && (bgStops?.isEmpty ?? true) && bgAngle == nil && ink == nil && accent == nil
    }

    private enum CodingKeys: String, CodingKey {
        case bg, bgEnd, bgStops, bgAngle, ink, accent
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.bg = Self.normalizeHex(try c.decodeIfPresent(String.self, forKey: .bg))
        self.bgEnd = Self.normalizeHex(try c.decodeIfPresent(String.self, forKey: .bgEnd))
        let rawStops = try c.decodeIfPresent([String].self, forKey: .bgStops)?.compactMap(Self.normalizeHex)
        self.bgStops = (rawStops?.count ?? 0) >= 2 ? rawStops : nil
        self.bgAngle = try c.decodeIfPresent(Double.self, forKey: .bgAngle)
        self.ink = Self.normalizeHex(try c.decodeIfPresent(String.self, forKey: .ink))
        self.accent = Self.normalizeHex(try c.decodeIfPresent(String.self, forKey: .accent))
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(Self.normalizeHex(bg), forKey: .bg)
        try c.encodeIfPresent(Self.normalizeHex(bgEnd), forKey: .bgEnd)
        try c.encodeIfPresent(bgStops?.compactMap(Self.normalizeHex), forKey: .bgStops)
        try c.encodeIfPresent(bgAngle, forKey: .bgAngle)
        try c.encodeIfPresent(Self.normalizeHex(ink), forKey: .ink)
        try c.encodeIfPresent(Self.normalizeHex(accent), forKey: .accent)
    }

    public static func normalizeHex(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let clean = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        guard clean.count == 6, clean.allSatisfy({ $0.isHexDigit }) else {
            return nil
        }
        return "#" + clean.uppercased()
    }
}

public struct WidgetStyle: Codable, Equatable, Sendable {
    public var theme: WidgetSurfaceTheme
    public var gradientTo: WidgetSurfaceTheme?
    public var gradientDirection: GradientDirectionToken?
    public var accent: ColorToken?
    public var font: FontToken?
    public var custom: CustomPalette?
    public var border: WidgetBorderStyle?
    public var pattern: BackgroundPatternToken?
    public var typeScale: TypographyScale?

    public init(
        theme: WidgetSurfaceTheme = .adaptive,
        gradientTo: WidgetSurfaceTheme? = nil,
        gradientDirection: GradientDirectionToken? = nil,
        accent: ColorToken? = nil,
        font: FontToken? = nil,
        custom: CustomPalette? = nil,
        border: WidgetBorderStyle? = nil,
        pattern: BackgroundPatternToken? = nil,
        typeScale: TypographyScale? = nil
    ) {
        self.theme = theme
        self.gradientTo = gradientTo
        self.gradientDirection = gradientDirection
        self.accent = accent
        self.font = font
        self.custom = (custom?.isEmpty == true) ? nil : custom
        self.border = border
        self.pattern = pattern
        self.typeScale = typeScale
    }
}

public struct WidgetStateFrom: Codable, Equatable, Sendable {
    public var source: String
    public var field: String

    public init(source: String, field: String) {
        self.source = source
        self.field = field
    }
}

public struct ChecklistEntry: Codable, Equatable, Sendable {
    public var label: String
    public var done: Bool

    public init(label: String, done: Bool) {
        self.label = label
        self.done = done
    }
}

public enum WidgetStateType: String, Codable, Sendable {
    case number, text, flag, choice, date, list, series, checklist
}

public enum WidgetStateDecl: Codable, Equatable, Sendable {
    case number(key: String, initial: Double, min: Double? = nil, max: Double? = nil, from: WidgetStateFrom? = nil)
    case text(key: String, initial: String, from: WidgetStateFrom? = nil)
    case flag(key: String, initial: Bool, from: WidgetStateFrom? = nil)
    case choice(key: String, options: [String], initial: String, from: WidgetStateFrom? = nil)
    case date(key: String, initial: String?, from: WidgetStateFrom? = nil)
    case list(key: String, initial: [String], from: WidgetStateFrom? = nil)
    case series(key: String, initial: [Double], from: WidgetStateFrom? = nil)
    case checklist(key: String, initial: [ChecklistEntry], from: WidgetStateFrom? = nil)

    public var key: String {
        switch self {
        case .number(let k, _, _, _, _),
             .text(let k, _, _),
             .flag(let k, _, _),
             .choice(let k, _, _, _),
             .date(let k, _, _),
             .list(let k, _, _),
             .series(let k, _, _),
             .checklist(let k, _, _):
            return k
        }
    }

    public var stateType: WidgetStateType {
        switch self {
        case .number: return .number
        case .text: return .text
        case .flag: return .flag
        case .choice: return .choice
        case .date: return .date
        case .list: return .list
        case .series: return .series
        case .checklist: return .checklist
        }
    }

    public var from: WidgetStateFrom? {
        switch self {
        case .number(_, _, _, _, let f),
             .text(_, _, let f),
             .flag(_, _, let f),
             .choice(_, _, _, let f),
             .date(_, _, let f),
             .list(_, _, let f),
             .series(_, _, let f),
             .checklist(_, _, let f):
            return f
        }
    }

    private enum CodingKeys: String, CodingKey {
        case key, type, initial, min, max, options, from
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let key = try c.decode(String.self, forKey: .key)
        let type = try c.decode(WidgetStateType.self, forKey: .type)
        let from = try c.decodeIfPresent(WidgetStateFrom.self, forKey: .from)

        switch type {
        case .number:
            let initial = try c.decode(Double.self, forKey: .initial)
            let minVal = try c.decodeIfPresent(Double.self, forKey: .min)
            let maxVal = try c.decodeIfPresent(Double.self, forKey: .max)
            self = .number(key: key, initial: initial == 0 ? 0 : initial, min: minVal, max: maxVal, from: from)
        case .text:
            let initial = try c.decode(String.self, forKey: .initial)
            self = .text(key: key, initial: initial, from: from)
        case .flag:
            let initial = try c.decode(Bool.self, forKey: .initial)
            self = .flag(key: key, initial: initial, from: from)
        case .choice:
            let options = try c.decode([String].self, forKey: .options)
            let initial = try c.decode(String.self, forKey: .initial)
            self = .choice(key: key, options: options, initial: initial, from: from)
        case .date:
            let initial = try c.decodeIfPresent(String.self, forKey: .initial)
            self = .date(key: key, initial: initial, from: from)
        case .list:
            let initial = try c.decode([String].self, forKey: .initial)
            self = .list(key: key, initial: initial, from: from)
        case .series:
            let initial = try c.decode([Double].self, forKey: .initial)
            self = .series(key: key, initial: initial, from: from)
        case .checklist:
            let initial = try c.decode([ChecklistEntry].self, forKey: .initial)
            self = .checklist(key: key, initial: initial, from: from)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(key, forKey: .key)
        try c.encode(stateType, forKey: .type)
        switch self {
        case .number(_, let initial, let minVal, let maxVal, let from):
            try c.encode(initial == 0 ? 0 : initial, forKey: .initial)
            try c.encodeIfPresent(minVal, forKey: .min)
            try c.encodeIfPresent(maxVal, forKey: .max)
            try c.encodeIfPresent(from, forKey: .from)
        case .text(_, let initial, let from):
            try c.encode(initial, forKey: .initial)
            try c.encodeIfPresent(from, forKey: .from)
        case .flag(_, let initial, let from):
            try c.encode(initial, forKey: .initial)
            try c.encodeIfPresent(from, forKey: .from)
        case .choice(_, let options, let initial, let from):
            try c.encode(options, forKey: .options)
            try c.encode(initial, forKey: .initial)
            try c.encodeIfPresent(from, forKey: .from)
        case .date(_, let initial, let from):
            // DateStateDeclSchema requires `"initial": null` when empty (not omitted)
            if let initial {
                try c.encode(initial, forKey: .initial)
            } else {
                try c.encodeNil(forKey: .initial)
            }
            try c.encodeIfPresent(from, forKey: .from)
        case .list(_, let initial, let from):
            try c.encode(initial, forKey: .initial)
            try c.encodeIfPresent(from, forKey: .from)
        case .series(_, let initial, let from):
            try c.encode(initial, forKey: .initial)
            try c.encodeIfPresent(from, forKey: .from)
        case .checklist(_, let initial, let from):
            try c.encode(initial, forKey: .initial)
            try c.encodeIfPresent(from, forKey: .from)
        }
    }
}

public enum WidgetScalarValue: Codable, Equatable, Sendable, ExpressibleByStringLiteral, ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral, ExpressibleByBooleanLiteral {
    case string(String)
    case number(Double)
    case bool(Bool)

    public init(stringLiteral value: String) { self = .string(value) }
    public init(integerLiteral value: Int) { self = .number(Double(value)) }
    public init(floatLiteral value: Double) { self = .number(value) }
    public init(booleanLiteral value: Bool) { self = .bool(value) }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid scalar value") }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        }
    }
}

public struct WidgetSourceParam: Codable, Equatable, Sendable {
    public var name: String
    public var value: WidgetScalarValue

    public init(name: String, value: WidgetScalarValue) {
        self.name = name
        self.value = value
    }
}

public struct WidgetSourceDecl: Codable, Equatable, Sendable {
    public var id: String
    public var kind: String
    public var params: [WidgetSourceParam]?
    public var refresh: WidgetRefreshCadence?

    public init(id: String, kind: String, params: [WidgetSourceParam]? = nil, refresh: WidgetRefreshCadence? = nil) {
        self.id = id
        self.kind = kind
        self.params = params
        self.refresh = refresh
    }
}

public struct WidgetAccessoryProgress: Codable, Equatable, Sendable {
    public var value: String
    public var goal: NumOperand

    public init(value: String, goal: NumOperand) {
        self.value = value
        self.goal = goal
    }
}

public struct WidgetAccessorySpec: Codable, Equatable, Sendable {
    public var title: String
    public var subtitle: String?
    public var icon: String?
    public var progress: WidgetAccessoryProgress?

    public init(title: String, subtitle: String? = nil, icon: String? = nil, progress: WidgetAccessoryProgress? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.progress = progress
    }
}

public struct WidgetActionArg: Codable, Equatable, Sendable {
    public var name: String
    public var value: WidgetScalarValue

    public init(name: String, value: WidgetScalarValue) {
        self.name = name
        self.value = value
    }
}

public indirect enum WidgetAction: Codable, Equatable, Sendable {
    case increment(key: String, step: Double, wrap: Bool? = nil)
    case toggleItem(key: String, index: Int)
    case toggleFlag(key: String)
    case cycle(key: String)
    case set(key: String, value: WidgetScalarValue)
    case reset(keys: [String]? = nil)
    case pushSeries(key: String, value: NumOperand, maxLength: Int? = nil)
    case batch(actions: [WidgetAction])
    case undo
    case openURL(url: String)
    case refresh
    case askAI
    case confirmWrite(source: String, write: String, args: [WidgetActionArg]? = nil)

    private enum CodingKeys: String, CodingKey {
        case type, key, keys, step, wrap, index, value, maxLength, actions, url, source, write, args
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let type = try c.decode(String.self, forKey: .type)
        switch type {
        case "increment":
            self = .increment(
                key: try c.decode(String.self, forKey: .key),
                step: try c.decode(Double.self, forKey: .step),
                wrap: try c.decodeIfPresent(Bool.self, forKey: .wrap)
            )
        case "toggleItem":
            self = .toggleItem(
                key: try c.decode(String.self, forKey: .key),
                index: try c.decode(Int.self, forKey: .index)
            )
        case "toggleFlag":
            self = .toggleFlag(key: try c.decode(String.self, forKey: .key))
        case "cycle":
            self = .cycle(key: try c.decode(String.self, forKey: .key))
        case "set":
            self = .set(
                key: try c.decode(String.self, forKey: .key),
                value: try c.decode(WidgetScalarValue.self, forKey: .value)
            )
        case "reset":
            self = .reset(keys: try c.decodeIfPresent([String].self, forKey: .keys))
        case "pushSeries":
            self = .pushSeries(
                key: try c.decode(String.self, forKey: .key),
                value: try c.decode(NumOperand.self, forKey: .value),
                maxLength: try c.decodeIfPresent(Int.self, forKey: .maxLength)
            )
        case "batch":
            self = .batch(actions: try c.decode([WidgetAction].self, forKey: .actions))
        case "undo":
            self = .undo
        case "openURL":
            self = .openURL(url: try c.decode(String.self, forKey: .url))
        case "refresh":
            self = .refresh
        case "askAI":
            self = .askAI
        case "confirmWrite":
            self = .confirmWrite(
                source: try c.decode(String.self, forKey: .source),
                write: try c.decode(String.self, forKey: .write),
                args: try c.decodeIfPresent([WidgetActionArg].self, forKey: .args)
            )
        default:
            throw DecodingError.dataCorruptedError(forKey: .type, in: c, debugDescription: "Unknown action type: \(type)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .increment(let key, let step, let wrap):
            try c.encode("increment", forKey: .type)
            try c.encode(key, forKey: .key)
            try c.encode(step, forKey: .step)
            try c.encodeIfPresent(wrap, forKey: .wrap)
        case .toggleItem(let key, let index):
            try c.encode("toggleItem", forKey: .type)
            try c.encode(key, forKey: .key)
            try c.encode(index, forKey: .index)
        case .toggleFlag(let key):
            try c.encode("toggleFlag", forKey: .type)
            try c.encode(key, forKey: .key)
        case .cycle(let key):
            try c.encode("cycle", forKey: .type)
            try c.encode(key, forKey: .key)
        case .set(let key, let value):
            try c.encode("set", forKey: .type)
            try c.encode(key, forKey: .key)
            try c.encode(value, forKey: .value)
        case .reset(let keys):
            try c.encode("reset", forKey: .type)
            try c.encodeIfPresent(keys, forKey: .keys)
        case .pushSeries(let key, let value, let maxLength):
            try c.encode("pushSeries", forKey: .type)
            try c.encode(key, forKey: .key)
            try c.encode(value, forKey: .value)
            try c.encodeIfPresent(maxLength, forKey: .maxLength)
        case .batch(let actions):
            try c.encode("batch", forKey: .type)
            try c.encode(actions, forKey: .actions)
        case .undo:
            try c.encode("undo", forKey: .type)
        case .openURL(let url):
            try c.encode("openURL", forKey: .type)
            try c.encode(url, forKey: .url)
        case .refresh:
            try c.encode("refresh", forKey: .type)
        case .askAI:
            try c.encode("askAI", forKey: .type)
        case .confirmWrite(let source, let write, let args):
            try c.encode("confirmWrite", forKey: .type)
            try c.encode(source, forKey: .source)
            try c.encode(write, forKey: .write)
            try c.encodeIfPresent(args, forKey: .args)
        }
    }
}

public struct WidgetSpec: Codable, Equatable, Sendable {
    public var format: Int
    public var id: String
    public var title: String
    public var family: WidgetFamilySize
    public var style: WidgetStyle
    public var state: [WidgetStateDecl]
    public var derived: [WidgetDerivedDecl]?
    public var sources: [WidgetSourceDecl]?
    public var layout: WidgetLayout
    public var accessory: WidgetAccessorySpec?

    private enum CodingKeys: String, CodingKey {
        case format, id, title, family, style, state, derived, sources, layout, accessory
    }

    public init(
        format: Int = 2,
        id: String = "w-" + UUID().uuidString.prefix(8).lowercased(),
        title: String,
        family: WidgetFamilySize = .medium,
        style: WidgetStyle = WidgetStyle(),
        state: [WidgetStateDecl] = [],
        derived: [WidgetDerivedDecl]? = nil,
        sources: [WidgetSourceDecl]? = nil,
        layout: WidgetLayout,
        accessory: WidgetAccessorySpec? = nil
    ) {
        self.format = format
        self.id = id
        self.title = title
        self.family = family
        self.style = style
        self.state = state
        self.derived = derived
        self.sources = sources
        self.layout = layout
        self.accessory = accessory
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedFormat = try c.decodeIfPresent(Int.self, forKey: .format)
        guard decodedFormat == 2 else {
            throw DecodingError.dataCorruptedError(
                forKey: .format,
                in: c,
                debugDescription: "Expected WidgetSpec format == 2, got \(String(describing: decodedFormat))"
            )
        }
        format = 2
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ("w-" + UUID().uuidString.prefix(8).lowercased())
        title = try c.decode(String.self, forKey: .title)
        family = try c.decode(WidgetFamilySize.self, forKey: .family)
        style = try c.decode(WidgetStyle.self, forKey: .style)
        state = try c.decode([WidgetStateDecl].self, forKey: .state)
        derived = try c.decodeIfPresent([WidgetDerivedDecl].self, forKey: .derived)
        sources = try c.decodeIfPresent([WidgetSourceDecl].self, forKey: .sources)
        layout = try c.decode(WidgetLayout.self, forKey: .layout)
        accessory = try c.decodeIfPresent(WidgetAccessorySpec.self, forKey: .accessory)
    }

    public func stateDecl(for key: String) -> WidgetStateDecl? {
        state.first(where: { $0.key == key })
    }

    public var hasLiveSources: Bool {
        !(sources ?? []).isEmpty
    }

    public var primaryCadence: WidgetRefreshCadence {
        let cadences = (sources ?? []).compactMap(\.refresh)
        if cadences.contains(.fifteenMin) { return .fifteenMin }
        if cadences.contains(.thirtyMin) { return .thirtyMin }
        if cadences.contains(.hourly) { return .hourly }
        if cadences.contains(.daily) { return .daily }
        return hasLiveSources ? .hourly : .manual
    }

    public var stateTypesMap: [String: String] {
        Dictionary(uniqueKeysWithValues: state.map { ($0.key, $0.stateType.rawValue) })
    }

    /// True when the widget displays date/calendar math that rolls over at local midnight
    /// even without live data sources (countdowns, week strips, mini calendars, relative dates).
    public var needsMidnightRollover: Bool {
        func exprUsesDaysUntil(_ expr: WidgetExpr) -> Bool {
            switch expr {
            case .op(.daysUntil, _): return true
            case .op(_, let args): return args.contains(where: exprUsesDaysUntil)
            default: return false
            }
        }
        if (derived ?? []).contains(where: { exprUsesDaysUntil($0.expr) }) {
            return true
        }
        func nodeNeedsRollover(_ node: WidgetNode) -> Bool {
            switch node.kind {
            case .relativeDate, .weekStrip, .miniCalendar:
                return true
            case .when(let cond, let show, let otherwise):
                return exprUsesDaysUntil(cond) || nodeNeedsRollover(show) || (otherwise.map(nodeNeedsRollover) ?? false)
            default:
                return node.children.contains(where: nodeNeedsRollover)
            }
        }
        let allSlots = [layout.slots.header, layout.slots.primary, layout.slots.secondary, layout.slots.actions, layout.slots.footer]
        return allSlots.compactMap { $0 }.contains(where: nodeNeedsRollover)
    }
}

// MARK: - Platform-Neutral Capabilities

public struct SourceManifestField: Codable, Equatable, Sendable {
    public var name: String
    public var type: WidgetStateType

    public init(name: String, type: WidgetStateType) {
        self.name = name
        self.type = type
    }
}

public struct SourceManifestWrite: Codable, Equatable, Sendable {
    public var name: String
    public var description: String

    public init(name: String, description: String) {
        self.name = name
        self.description = description
    }
}

public struct CustomSourceCapability: Codable, Equatable, Sendable {
    public var id: String
    public var kind: String // rest | rss | mcp | shortcut
    public var name: String
    public var fields: [SourceManifestField]
    public var writes: [SourceManifestWrite]?

    public init(
        id: String,
        kind: String,
        name: String,
        fields: [SourceManifestField],
        writes: [SourceManifestWrite]? = nil
    ) {
        self.id = id
        self.kind = kind
        self.name = name
        self.fields = fields
        self.writes = (writes?.isEmpty == false) ? writes : nil
    }
}

public struct WidgetCapabilities: Codable, Equatable, Sendable {
    public var platform: String
    public var sources: [String: String]
    public var custom: [CustomSourceCapability]

    public init(platform: String = "ios", sources: [String: String] = [:], custom: [CustomSourceCapability] = []) {
        self.platform = platform
        self.sources = sources
        self.custom = custom
    }
}

// MARK: - Legacy Format-1 Detection (no migrator on client)

public struct LegacyV1WidgetPayload: Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var rawSpecJSON: Data
    public var rawSnapshotJSON: Data?

    public init(id: String, title: String, rawSpecJSON: Data, rawSnapshotJSON: Data? = nil) {
        self.id = id
        self.title = title
        self.rawSpecJSON = rawSpecJSON
        self.rawSnapshotJSON = rawSnapshotJSON
    }

    public static func detect(
        idFallback: String,
        titleFallback: String,
        specData: Data,
        snapshotData: Data? = nil
    ) -> LegacyV1WidgetPayload? {
        guard let obj = try? JSONSerialization.jsonObject(with: specData) as? [String: Any] else {
            return nil
        }
        if let fmt = obj["format"] as? Int, fmt == 2 {
            return nil
        }
        let id = (obj["id"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? idFallback
        let title = (obj["title"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? titleFallback
        return LegacyV1WidgetPayload(id: id, title: title, rawSpecJSON: specData, rawSnapshotJSON: snapshotData)
    }
}
