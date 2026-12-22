import Foundation

// LLD §4.1 — Declarative WidgetSpec AST (Codable). The LLM may ONLY emit this
// typed JSON (App Store 2.5.2). Rendering happens through pre-compiled SwiftUI
// in DeclarativeWidgetView; unknown node types are rejected at decode time.

public enum RelativeDateStyle: String, Codable, Sendable { case relative, timer, offset }
public enum ImageContentMode: String, Codable, Sendable { case fill, fit }
public enum GaugeDisplayStyle: String, Codable, Sendable { case arc, linear }

public struct ActivityRingSpec: Codable, Equatable, Sendable {
    public var label: String
    public var valueBindKey: String
    public var goalBindKey: String
    public var color: ColorToken
    public init(label: String, valueBindKey: String, goalBindKey: String, color: ColorToken = .accent) {
        self.label = label; self.valueBindKey = valueBindKey; self.goalBindKey = goalBindKey; self.color = color
    }
}

public struct StackedBarSegmentSpec: Codable, Equatable, Sendable {
    public var label: String
    public var valueBindKey: String
    public var color: ColorToken
    public init(label: String, valueBindKey: String, color: ColorToken = .accent) {
        self.label = label; self.valueBindKey = valueBindKey; self.color = color
    }
}

public struct AccessorySummarySpec: Codable, Equatable, Sendable {
    public var title: String
    public var titleBindKey: String?
    public var subtitle: String
    public var subtitleBindKey: String?
    public var sfSymbol: String?

    private enum CodingKeys: String, CodingKey {
        case title, titleBindKey, subtitle, subtitleBindKey, sfSymbol
    }

    public init(title: String, titleBindKey: String? = nil, subtitle: String = "", subtitleBindKey: String? = nil, sfSymbol: String? = nil) {
        self.title = title; self.titleBindKey = titleBindKey; self.subtitle = subtitle
        self.subtitleBindKey = subtitleBindKey; self.sfSymbol = sfSymbol
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        titleBindKey = try c.decodeIfPresent(String.self, forKey: .titleBindKey)
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        subtitleBindKey = try c.decodeIfPresent(String.self, forKey: .subtitleBindKey)
        sfSymbol = try c.decodeIfPresent(String.self, forKey: .sfSymbol)
    }
}

public struct WidgetBuildResult: Codable, Equatable, Sendable {
    public var spec: WidgetSpec
    public var initialSnapshot: WidgetSnapshot?
    public var isSnapshotPatch: Bool

    private enum CodingKeys: String, CodingKey {
        case spec, initialSnapshot
    }

    public init(spec: WidgetSpec, initialSnapshot: WidgetSnapshot? = nil, isSnapshotPatch: Bool = false) {
        self.spec = spec
        self.initialSnapshot = initialSnapshot
        self.isSnapshotPatch = isSnapshotPatch
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        spec = try c.decode(WidgetSpec.self, forKey: .spec)
        initialSnapshot = try c.decodeIfPresent(WidgetSnapshot.self, forKey: .initialSnapshot)
        isSnapshotPatch = false
    }
}

public struct WidgetSpec: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var id: String
    public var title: String
    public var kind: WidgetKind
    public var surfaceTheme: WidgetSurfaceTheme
    public var typographyScale: TypographyScale
    public var showProgress: Bool
    public var refreshPolicy: WidgetRefreshPolicy
    public var dataSourceBindings: [WidgetDataBinding]
    public var allowedDomains: [String]
    public var confirmWriteActions: Bool
    public var allowRoundedLocation: Bool
    public var pauseAfter7DaysInactive: Bool
    public var backgroundGradientTo: WidgetSurfaceTheme?
    public var accentColor: ColorToken?
    public var fontDesign: FontDesignToken?
    public var customBgHex: String?
    public var customBgEndHex: String?
    public var customInkHex: String?
    public var gradientDirection: GradientDirectionToken?
    public var borderStyle: WidgetBorderStyle?
    public var backgroundPattern: BackgroundPatternToken?
    public var preferredFamily: WidgetFamilySize?
    public var accessorySummary: AccessorySummarySpec?
    /// Safe derived snapshot expressions evaluated at render time (never persisted over raw state).
    public var computed: [String: WidgetComputedExpression]?
    /// Optional designer-tuned layout shell; omit or use `.custom` to render `rootNode` directly.
    public var layout: WidgetLayoutShell?
    /// Named content slots used when `layout` is one of the designer shells.
    public var slots: WidgetLayoutSlots?
    /// Reusable, named layout fragments. Component bodies share the widget snapshot.
    public var components: [String: WidgetNode]
    public var rootNode: WidgetNode

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, id, title, kind, surfaceTheme, typographyScale
        case showProgress, refreshPolicy, dataSourceBindings, allowedDomains
        case confirmWriteActions, allowRoundedLocation, pauseAfter7DaysInactive
        case backgroundGradientTo, accentColor, fontDesign
        case customBgHex, customBgEndHex, customInkHex
        case gradientDirection, borderStyle, backgroundPattern, preferredFamily
        case accessorySummary, computed, layout, slots, components, rootNode
    }

    public init(schemaVersion: Int = WidgetSpecMigrator.currentVersion, id: String, title: String, kind: WidgetKind,
                surfaceTheme: WidgetSurfaceTheme, typographyScale: TypographyScale = .normal,
                showProgress: Bool = true, refreshPolicy: WidgetRefreshPolicy,
                dataSourceBindings: [WidgetDataBinding] = [], allowedDomains: [String] = [],
                confirmWriteActions: Bool = true, allowRoundedLocation: Bool = false,
                pauseAfter7DaysInactive: Bool = false,
                backgroundGradientTo: WidgetSurfaceTheme? = nil,
                accentColor: ColorToken? = nil,
                fontDesign: FontDesignToken? = nil,
                customBgHex: String? = nil,
                customBgEndHex: String? = nil,
                customInkHex: String? = nil,
                gradientDirection: GradientDirectionToken? = nil,
                borderStyle: WidgetBorderStyle? = nil,
                backgroundPattern: BackgroundPatternToken? = nil,
                preferredFamily: WidgetFamilySize? = nil,
                accessorySummary: AccessorySummarySpec? = nil,
                computed: [String: WidgetComputedExpression]? = nil,
                layout: WidgetLayoutShell? = nil,
                slots: WidgetLayoutSlots? = nil,
                components: [String: WidgetNode] = [:],
                rootNode: WidgetNode) {
        self.schemaVersion = schemaVersion
        self.id = id
        self.title = title
        self.kind = kind
        self.surfaceTheme = surfaceTheme
        self.typographyScale = typographyScale
        self.showProgress = showProgress
        self.refreshPolicy = refreshPolicy
        self.dataSourceBindings = dataSourceBindings
        self.allowedDomains = allowedDomains
        self.confirmWriteActions = confirmWriteActions
        self.allowRoundedLocation = allowRoundedLocation
        self.pauseAfter7DaysInactive = pauseAfter7DaysInactive
        self.backgroundGradientTo = backgroundGradientTo
        self.accentColor = accentColor
        self.fontDesign = fontDesign
        self.customBgHex = customBgHex
        self.customBgEndHex = customBgEndHex
        self.customInkHex = customInkHex
        self.gradientDirection = gradientDirection
        self.borderStyle = borderStyle
        self.backgroundPattern = backgroundPattern
        self.preferredFamily = preferredFamily
        self.accessorySummary = accessorySummary
        self.computed = computed
        self.layout = layout
        self.slots = slots
        self.components = components
        self.rootNode = rootNode
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ("w-custom-" + UUID().uuidString.prefix(8).lowercased())
        title = try c.decode(String.self, forKey: .title)
        kind = try c.decodeIfPresent(WidgetKind.self, forKey: .kind) ?? .custom
        surfaceTheme = try c.decodeIfPresent(WidgetSurfaceTheme.self, forKey: .surfaceTheme) ?? .adaptive
        typographyScale = try c.decodeIfPresent(TypographyScale.self, forKey: .typographyScale) ?? .normal
        showProgress = try c.decodeIfPresent(Bool.self, forKey: .showProgress) ?? true
        refreshPolicy = try c.decodeIfPresent(WidgetRefreshPolicy.self, forKey: .refreshPolicy)
            ?? WidgetRefreshPolicy(mode: .local, cadence: .manualTap)
        dataSourceBindings = try c.decodeIfPresent([WidgetDataBinding].self, forKey: .dataSourceBindings)
            ?? [WidgetDataBinding(sourceType: .local)]
        allowedDomains = try c.decodeIfPresent([String].self, forKey: .allowedDomains) ?? []
        confirmWriteActions = try c.decodeIfPresent(Bool.self, forKey: .confirmWriteActions) ?? true
        allowRoundedLocation = try c.decodeIfPresent(Bool.self, forKey: .allowRoundedLocation) ?? false
        pauseAfter7DaysInactive = try c.decodeIfPresent(Bool.self, forKey: .pauseAfter7DaysInactive) ?? false
        backgroundGradientTo = try c.decodeIfPresent(WidgetSurfaceTheme.self, forKey: .backgroundGradientTo)
        accentColor = try c.decodeIfPresent(ColorToken.self, forKey: .accentColor)
        fontDesign = try c.decodeIfPresent(FontDesignToken.self, forKey: .fontDesign)
        customBgHex = try c.decodeIfPresent(String.self, forKey: .customBgHex)
        customBgEndHex = try c.decodeIfPresent(String.self, forKey: .customBgEndHex)
        customInkHex = try c.decodeIfPresent(String.self, forKey: .customInkHex)
        gradientDirection = try c.decodeIfPresent(GradientDirectionToken.self, forKey: .gradientDirection)
        borderStyle = try c.decodeIfPresent(WidgetBorderStyle.self, forKey: .borderStyle)
        backgroundPattern = try c.decodeIfPresent(BackgroundPatternToken.self, forKey: .backgroundPattern)
        preferredFamily = try c.decodeIfPresent(WidgetFamilySize.self, forKey: .preferredFamily)
        accessorySummary = try c.decodeIfPresent(AccessorySummarySpec.self, forKey: .accessorySummary)
        computed = try c.decodeIfPresent([String: WidgetComputedExpression].self, forKey: .computed)
        layout = try c.decodeIfPresent(WidgetLayoutShell.self, forKey: .layout)
        slots = try c.decodeIfPresent(WidgetLayoutSlots.self, forKey: .slots)
        components = try c.decodeIfPresent([String: WidgetNode].self, forKey: .components) ?? [:]
        if let decodedRoot = try c.decodeIfPresent(WidgetNode.self, forKey: .rootNode) {
            rootNode = decodedRoot
        } else if let slots, !slots.isEmpty, let layout, layout != .custom {
            // Allow compact shell-only specs to omit rootNode; synthesize a clean fallback tree.
            rootNode = .vStack(spacing: 8, alignment: "leading", surfaceColor: nil, children: slots.allNodes.map(\.node))
        } else {
            throw DecodingError.keyNotFound(
                CodingKeys.rootNode,
                DecodingError.Context(codingPath: c.codingPath, debugDescription: "rootNode is required unless layout (non-custom) and non-empty slots are provided.")
            )
        }
    }
}

public enum WidgetKind: String, Codable, Sendable { case meeting, launch, pickleball, water, github, custom }
public enum WidgetSurfaceTheme: String, Codable, Sendable, CaseIterable {
    case adaptive, obsidian, slate, cream, cobalt, berry, lime, teal, sky, amber, plum, emerald
}
public enum TypographyScale: String, Codable, Sendable { case normal, large }
public enum FontDesignToken: String, Codable, Sendable, CaseIterable {
    case system, rounded, serif, monospaced
    case avenirNext, futura, georgia, helveticaNeue
    case americanTypewriter, menlo, copperplate, optima

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .rounded: return "Rounded"
        case .serif: return "Serif"
        case .monospaced: return "Mono"
        case .avenirNext: return "Avenir"
        case .futura: return "Futura"
        case .georgia: return "Georgia"
        case .helveticaNeue: return "Helvetica"
        case .americanTypewriter: return "Typewriter"
        case .menlo: return "Menlo"
        case .copperplate: return "Copperplate"
        case .optima: return "Optima"
        }
    }

    /// Returns concrete PostScript font names for custom typefaces, or nil for system design tokens.
    public var customFontName: String? {
        customFontName(bold: false)
    }

    public func customFontName(bold: Bool) -> String? {
        switch self {
        case .system, .rounded, .serif, .monospaced: return nil
        case .avenirNext: return bold ? "AvenirNext-Bold" : "AvenirNext-Medium"
        case .futura: return bold ? "Futura-Bold" : "Futura-Medium"
        case .georgia: return bold ? "Georgia-Bold" : "Georgia"
        case .helveticaNeue: return bold ? "HelveticaNeue-Bold" : "HelveticaNeue"
        case .americanTypewriter: return bold ? "AmericanTypewriter-Bold" : "AmericanTypewriter"
        case .menlo: return bold ? "Menlo-Bold" : "Menlo-Regular"
        case .copperplate: return bold ? "Copperplate-Bold" : "Copperplate"
        case .optima: return bold ? "Optima-Bold" : "Optima-Regular"
        }
    }
}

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
public enum RefreshMode: String, Codable, Sendable { case local, aiSummary }
public enum RefreshCadence: String, Codable, Sendable { case autoIOS, hourly, manualTap, whenUnlocked }

public struct WidgetRefreshPolicy: Codable, Equatable, Sendable {
    public var mode: RefreshMode
    public var cadence: RefreshCadence
    public init(mode: RefreshMode, cadence: RefreshCadence) { self.mode = mode; self.cadence = cadence }
}

public struct WidgetDataBinding: Codable, Equatable, Sendable {
    public var sourceType: BindingSourceType
    public var sourceId: String?
    public var mcpToolName: String?
    public var mcpArgumentsJSON: String?
    public var fieldMap: [String: String]?
    public var readOnly: Bool
    private enum CodingKeys: String, CodingKey {
        case sourceType, sourceId, mcpToolName, mcpArgumentsJSON, fieldMap, readOnly
    }
    public init(
        sourceType: BindingSourceType,
        sourceId: String? = nil,
        mcpToolName: String? = nil,
        mcpArgumentsJSON: String? = nil,
        fieldMap: [String: String]? = nil,
        readOnly: Bool = true
    ) {
        self.sourceType = sourceType
        self.sourceId = sourceId
        self.mcpToolName = mcpToolName
        self.mcpArgumentsJSON = mcpArgumentsJSON
        self.fieldMap = fieldMap
        self.readOnly = readOnly
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sourceType = try c.decode(BindingSourceType.self, forKey: .sourceType)
        sourceId = try c.decodeIfPresent(String.self, forKey: .sourceId)
        mcpToolName = try c.decodeIfPresent(String.self, forKey: .mcpToolName)
        mcpArgumentsJSON = try c.decodeIfPresent(String.self, forKey: .mcpArgumentsJSON)
        fieldMap = try c.decodeIfPresent([String: String].self, forKey: .fieldMap)
        readOnly = try c.decodeIfPresent(Bool.self, forKey: .readOnly) ?? true
    }
}

public enum BindingSourceType: String, Codable, Sendable { case local, eventKit, healthKit, openMeteo, restToken, remoteMCP }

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

public enum ColorToken: String, Codable, Sendable, CaseIterable {
    case ink, muted, accent, blue, indigo, purple, pink, coral, red, orange, amber, yellow, lime, green, mint, teal, cyan
}
public enum ButtonTone: String, Codable, Sendable { case whitePill, primary, subtle, undoPill }

public struct ScoreTileSpec: Codable, Equatable, Sendable {
    public var label: String
    public var bindKey: String
    public var color: ColorToken?
    public var action: WidgetAction
    public init(label: String, bindKey: String, color: ColorToken? = nil, action: WidgetAction) {
        self.label = label; self.bindKey = bindKey; self.color = color; self.action = action
    }
}

public indirect enum WidgetNode: Equatable, Sendable {
    case vStack(spacing: Double?, alignment: String?, surfaceColor: ColorToken?, children: [WidgetNode])
    case hStack(spacing: Double?, surfaceColor: ColorToken?, children: [WidgetNode])
    case zStack(alignment: String?, surfaceColor: ColorToken?, children: [WidgetNode])
    case spacer
    case text(content: String, style: TextStyleToken, maxLines: Int?, bindKey: String?, color: ColorToken?)
    case badge(label: String, color: ColorToken, bindKey: String?)
    case bulletList(bindKey: String, fallbackItems: [String])
    case dotMatrix(totalDots: Int, completedBindKey: String, totalBindKey: String, color: ColorToken?)
    case progressRing(valueBindKey: String, goalBindKey: String, unitLabel: String, color: ColorToken?)
    case scoreGrid(left: ScoreTileSpec, right: ScoreTileSpec)
    case checklist(itemsBindKey: String, checkedColor: ColorToken?)
    case actionButton(label: String, style: ButtonTone, color: ColorToken?, action: WidgetAction)
    case icon(sfSymbol: String, size: Double?, color: ColorToken?, chip: Bool)
    case divider
    case progressBar(valueBindKey: String, goalBindKey: String, label: String?, color: ColorToken?)
    case barChart(valuesBindKey: String, labelsBindKey: String?, maxBars: Int?, color: ColorToken?, highlightColor: ColorToken?, barColors: [ColorToken]?)
    case relativeDate(timestampBindKey: String, style: RelativeDateStyle, fallbackText: String?, color: ColorToken?)
    case familyFilter(families: [WidgetFamilySize], child: WidgetNode)
    case grid(columns: Int, spacing: Double?, children: [WidgetNode])
    case image(urlBindKey: String?, url: String?, width: Double?, height: Double?, cornerRadius: Double?, contentMode: ImageContentMode, circular: Bool, fallbackSymbol: String?)
    case qrCode(content: String, bindKey: String?, size: Double?, color: ColorToken?)
    case mapSnapshot(latBindKey: String?, lonBindKey: String?, latitude: Double?, longitude: Double?, label: String?, width: Double?, height: Double?, cornerRadius: Double?)
    case sparkline(valuesBindKey: String, color: ColorToken?, filled: Bool, height: Double?)
    case gauge(valueBindKey: String, minValue: Double, maxValue: Double, label: String?, unitLabel: String?, style: GaugeDisplayStyle, color: ColorToken?)
    case activityRings(rings: [ActivityRingSpec], size: Double?)
    case heatmap(valuesBindKey: String, columns: Int, color: ColorToken?, maxIntensity: Double?)
    case stackedBar(segments: [StackedBarSegmentSpec], height: Double?, showLegend: Bool)
    case deltaBadge(valueBindKey: String, suffix: String?, positiveColor: ColorToken?, negativeColor: ColorToken?)
    case weekStrip(highlightedDaysBindKey: String?, color: ColorToken?)
    case miniCalendar(highlightedDaysBindKey: String?, color: ColorToken?)
    case component(name: String)
    case when(condition: WidgetExpression, show: WidgetNode, otherwise: WidgetNode?)
    case toggleButton(label: String, stateKey: String, onLabel: String?, offLabel: String?, onColor: ColorToken?, offColor: ColorToken?, icon: String?)
    case stepper(counterKey: String, label: String?, step: Double, minValue: Double?, maxValue: Double?, unitLabel: String?, color: ColorToken?)
    case quickAddRow(counterKey: String, amounts: [Double], unitLabel: String?, maxValue: Double?, color: ColorToken?)
    case statePicker(stateKey: String, options: [String], color: ColorToken?)
    case refreshButton(label: String?, color: ColorToken?)

    public var children: [WidgetNode] {
        switch self {
        case .vStack(_, _, _, let c), .hStack(_, _, let c), .zStack(_, _, let c), .grid(_, _, let c): return c
        case .familyFilter(_, let child): return [child]
        case .when(_, let show, let otherwise): return [show] + (otherwise.map { [$0] } ?? [])
        default: return []
        }
    }

    func mapChildren(_ transform: (WidgetNode) throws -> WidgetNode) rethrows -> WidgetNode {
        switch self {
        case .vStack(let spacing, let alignment, let surfaceColor, let children):
            return .vStack(spacing: spacing, alignment: alignment, surfaceColor: surfaceColor, children: try children.map(transform))
        case .hStack(let spacing, let surfaceColor, let children):
            return .hStack(spacing: spacing, surfaceColor: surfaceColor, children: try children.map(transform))
        case .zStack(let alignment, let surfaceColor, let children):
            return .zStack(alignment: alignment, surfaceColor: surfaceColor, children: try children.map(transform))
        case .familyFilter(let families, let child):
            return .familyFilter(families: families, child: try transform(child))
        case .grid(let columns, let spacing, let children):
            return .grid(columns: columns, spacing: spacing, children: try children.map(transform))
        case .when(let condition, let show, let otherwise):
            return .when(condition: condition, show: try transform(show), otherwise: try otherwise.map(transform))
        default:
            return self
        }
    }
}

public enum WidgetAction: Equatable, Sendable {
    case incrementCounter(counterKey: String, step: Double, minValue: Double?, maxValue: Double?, wrapToZero: Bool)
    case undoCounter(historyKey: String)
    case toggleChecklistItem(itemsKey: String, itemIndex: Int)
    case openURL(urlTemplate: String, domainHost: String)
    case openAskAI(widgetId: String)
    case confirmableWrite(actionId: String, mcpToolName: String, requiresTapAgain: Bool)
    case toggleFlag(flagKey: String)
    case cycleState(stateKey: String, options: [String])
    case setState(stateKey: String, value: String)
    case refreshData
}

