import Foundation

public struct ActivityRingItem: Codable, Equatable, Sendable {
    public var label: String
    public var value: String
    public var goal: NumOperand
    public var color: ColorToken

    public init(label: String, value: String, goal: NumOperand, color: ColorToken = .accent) {
        self.label = label
        self.value = value
        self.goal = goal
        self.color = color
    }
}

public struct StackedBarSegment: Codable, Equatable, Sendable {
    public var label: String
    public var value: String
    public var color: ColorToken

    public init(label: String, value: String, color: ColorToken = .accent) {
        self.label = label
        self.value = value
        self.color = color
    }
}

public struct ScoreTileSpec: Codable, Equatable, Sendable {
    public var label: String
    public var value: String
    public var color: ColorToken?
    public var action: WidgetAction

    public init(label: String, value: String, color: ColorToken? = nil, action: WidgetAction) {
        self.label = label
        self.value = value
        self.color = color
        self.action = action
    }
}

public struct ContainerBoxStyle: Equatable, Sendable {
    public var padding: Double?
    public var cornerRadius: Double?
    public var background: ColorToken?
    public var backgroundEnd: ColorToken?
    public var backgroundOpacity: Double?
    public var borderColor: ColorToken?
    public var borderWidth: Double?
    public var opacity: Double?
    public var offsetX: Double?
    public var offsetY: Double?
    public var action: WidgetAction?

    public init(
        padding: Double? = nil,
        cornerRadius: Double? = nil,
        background: ColorToken? = nil,
        backgroundEnd: ColorToken? = nil,
        backgroundOpacity: Double? = nil,
        borderColor: ColorToken? = nil,
        borderWidth: Double? = nil,
        opacity: Double? = nil,
        offsetX: Double? = nil,
        offsetY: Double? = nil,
        action: WidgetAction? = nil
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.background = background
        self.backgroundEnd = backgroundEnd
        self.backgroundOpacity = backgroundOpacity
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.opacity = opacity
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.action = action
    }

    public var hasVisualBox: Bool {
        padding != nil || cornerRadius != nil || background != nil || borderColor != nil || borderWidth != nil
    }
}

public struct TextOverrides: Equatable, Sendable {
    public var size: Double?
    public var weight: FontWeightToken?
    public var align: StackAlign?
    public var uppercase: Bool?
    public var font: FontToken?
    public var opacity: Double?
    public var offsetX: Double?
    public var offsetY: Double?

    public init(
        size: Double? = nil,
        weight: FontWeightToken? = nil,
        align: StackAlign? = nil,
        uppercase: Bool? = nil,
        font: FontToken? = nil,
        opacity: Double? = nil,
        offsetX: Double? = nil,
        offsetY: Double? = nil
    ) {
        self.size = size
        self.weight = weight
        self.align = align
        self.uppercase = uppercase
        self.font = font
        self.opacity = opacity
        self.offsetX = offsetX
        self.offsetY = offsetY
    }
}

public enum CoordOperand: Codable, Equatable, Sendable {
    case literal(Double)
    case ref(String)

    private enum CodingKeys: String, CodingKey {
        case ref
    }

    public init(from decoder: Decoder) throws {
        if let keyed = try? decoder.container(keyedBy: CodingKeys.self),
           let key = try keyed.decodeIfPresent(String.self, forKey: .ref) {
            self = .ref(key)
            return
        }
        let c = try decoder.singleValueContainer()
        self = .literal(try c.decode(Double.self))
    }

    public func encode(to encoder: Encoder) throws {
        switch self {
        case .literal(let d):
            var c = encoder.singleValueContainer()
            try c.encode(d)
        case .ref(let key):
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(key, forKey: .ref)
        }
    }
}

public struct WidgetNode: Codable, Equatable, Sendable {
    public var kind: WidgetNodeKind
    public var showIn: [WidgetFamilySize]?

    public init(kind: WidgetNodeKind, showIn: [WidgetFamilySize]? = nil) {
        self.kind = kind
        self.showIn = showIn
    }

    public indirect enum WidgetNodeKind: Equatable, Sendable {
        // Containers & spacing
        case vStack(spacing: Double?, align: StackAlign?, surface: ColorToken?, box: ContainerBoxStyle = ContainerBoxStyle(), children: [WidgetNode])
        case hStack(spacing: Double?, surface: ColorToken?, box: ContainerBoxStyle = ContainerBoxStyle(), children: [WidgetNode])
        case zStack(align: StackAlign?, anchor: ZStackAnchor? = nil, surface: ColorToken?, box: ContainerBoxStyle = ContainerBoxStyle(), children: [WidgetNode])
        case grid(columns: Int, spacing: Double?, box: ContainerBoxStyle = ContainerBoxStyle(), children: [WidgetNode])
        case spacer
        case divider(color: ColorToken? = nil, opacity: Double? = nil)

        // Vector primitives
        case shape(
            kind: ShapeKindToken,
            width: Double?,
            height: Double?,
            cornerRadius: Double?,
            fill: ColorToken?,
            fillEnd: ColorToken?,
            gradientDirection: GradientDirectionToken?,
            stroke: ColorToken?,
            strokeWidth: Double?,
            opacity: Double?,
            offsetX: Double?,
            offsetY: Double?
        )
        case path(
            d: String,
            viewBox: [Double],
            width: Double?,
            height: Double?,
            fill: ColorToken?,
            fillEnd: ColorToken?,
            gradientDirection: GradientDirectionToken?,
            stroke: ColorToken?,
            strokeWidth: Double?,
            opacity: Double?,
            offsetX: Double?,
            offsetY: Double?
        )

        // Media
        case icon(name: String, size: Double?, color: ColorToken?, chip: Bool?, opacity: Double? = nil, offsetX: Double? = nil, offsetY: Double? = nil)
        case image(url: String, width: Double?, height: Double?, cornerRadius: Double?, fit: ImageContentMode?, circular: Bool?, fallbackIcon: String?, opacity: Double? = nil)
        case qrCode(content: String, size: Double?, color: ColorToken?)
        case mapSnapshot(latitude: CoordOperand, longitude: CoordOperand, label: String?, width: Double?, height: Double?, cornerRadius: Double?)

        // Text & lists
        case text(content: String, style: TextStyleToken, maxLines: Int?, color: ColorToken?, overrides: TextOverrides = TextOverrides())
        case badge(label: String, color: ColorToken)
        case deltaBadge(value: String, suffix: String?, positiveColor: ColorToken?, negativeColor: ColorToken?)
        case bulletList(items: String, fallback: [String]?)

        // Progress
        case dotMatrix(dots: Int, value: String, goal: NumOperand, color: ColorToken?)
        case progressBar(value: String, goal: NumOperand, label: String?, color: ColorToken?)
        case progressRing(value: String, goal: NumOperand, unit: String?, color: ColorToken?)
        case activityRings(rings: [ActivityRingItem], size: Double?)
        case gauge(value: String, min: Double?, max: Double, label: String?, unit: String?, style: GaugeDisplayStyle?, color: ColorToken?)

        // Charts
        case barChart(values: String, labels: String?, maxBars: Int?, color: ColorToken?, highlightColor: ColorToken?, barColors: [ColorToken]?)
        case sparkline(values: String, color: ColorToken?, filled: Bool?, height: Double?)
        case heatmap(values: String, columns: Int, color: ColorToken?, maxIntensity: Double?)
        case stackedBar(segments: [StackedBarSegment], height: Double?, legend: Bool?)

        // Calendar & dates
        case weekStrip(highlightedDays: String?, color: ColorToken?)
        case miniCalendar(highlightedDays: String?, color: ColorToken?)
        case relativeDate(date: String, style: RelativeDateStyle?, fallback: String?, color: ColorToken?)

        // Interactive
        case scoreGrid(left: ScoreTileSpec, right: ScoreTileSpec)
        case checklist(items: String, checkedColor: ColorToken?)
        case actionButton(label: String, tone: ButtonTone?, color: ColorToken?, action: WidgetAction)
        case toggleButton(label: String, value: String, onLabel: String?, offLabel: String?, onColor: ColorToken?, offColor: ColorToken?, icon: String?)
        case stepper(value: String, label: String?, step: Double, unit: String?, color: ColorToken?)
        case quickAddRow(value: String, amounts: [Double], unit: String?, color: ColorToken?)
        case statePicker(value: String, color: ColorToken?)

        // Conditional
        case when(condition: WidgetExpr, show: WidgetNode, otherwise: WidgetNode?)

        // Forward-compatible crash-safe fallback
        case unknown(type: String)
    }

    public var children: [WidgetNode] {
        switch kind {
        case .vStack(_, _, _, _, let c), .hStack(_, _, _, let c), .zStack(_, _, _, _, let c), .grid(_, _, _, let c):
            return c
        case .when(_, let show, let otherwise):
            return [show] + (otherwise.map { [$0] } ?? [])
        default:
            return []
        }
    }

    public var hasUnknownNode: Bool {
        if case .unknown = kind { return true }
        return children.contains(where: \.hasUnknownNode)
    }

    private enum CodingKeys: String, CodingKey {
        case type, showIn
        case spacing, align, anchor, surface, children, columns
        case padding, background, backgroundEnd, backgroundOpacity, borderColor, borderWidth, opacity, offsetX, offsetY
        case kind, d, viewBox, fill, fillEnd, gradientDirection, stroke, strokeWidth
        case name, size, color, chip
        case url, width, height, cornerRadius, fit, circular, fallbackIcon
        case content, latitude, longitude, label
        case style, maxLines, weight, uppercase, font
        case value, suffix, positiveColor, negativeColor
        case items, fallback
        case dots, goal, unit, rings, min, max
        case values, labels, maxBars, highlightColor, barColors
        case filled, maxIntensity, segments, legend
        case highlightedDays, date
        case left, right, checkedColor
        case tone, action
        case onLabel, offLabel, onColor, offColor, icon
        case step, amounts
        case condition, show, otherwise
    }

    private static func decodeBox(_ c: KeyedDecodingContainer<CodingKeys>) throws -> ContainerBoxStyle {
        ContainerBoxStyle(
            padding: try c.decodeIfPresent(Double.self, forKey: .padding),
            cornerRadius: try c.decodeIfPresent(Double.self, forKey: .cornerRadius),
            background: try c.decodeIfPresent(ColorToken.self, forKey: .background),
            backgroundEnd: try c.decodeIfPresent(ColorToken.self, forKey: .backgroundEnd),
            backgroundOpacity: try c.decodeIfPresent(Double.self, forKey: .backgroundOpacity),
            borderColor: try c.decodeIfPresent(ColorToken.self, forKey: .borderColor),
            borderWidth: try c.decodeIfPresent(Double.self, forKey: .borderWidth),
            opacity: try c.decodeIfPresent(Double.self, forKey: .opacity),
            offsetX: try c.decodeIfPresent(Double.self, forKey: .offsetX),
            offsetY: try c.decodeIfPresent(Double.self, forKey: .offsetY),
            action: try c.decodeIfPresent(WidgetAction.self, forKey: .action)
        )
    }

    private static func encodeBox(_ box: ContainerBoxStyle, into c: inout KeyedEncodingContainer<CodingKeys>) throws {
        try c.encodeIfPresent(box.padding, forKey: .padding)
        try c.encodeIfPresent(box.cornerRadius, forKey: .cornerRadius)
        try c.encodeIfPresent(box.background, forKey: .background)
        try c.encodeIfPresent(box.backgroundEnd, forKey: .backgroundEnd)
        try c.encodeIfPresent(box.backgroundOpacity, forKey: .backgroundOpacity)
        try c.encodeIfPresent(box.borderColor, forKey: .borderColor)
        try c.encodeIfPresent(box.borderWidth, forKey: .borderWidth)
        try c.encodeIfPresent(box.opacity, forKey: .opacity)
        try c.encodeIfPresent(box.offsetX, forKey: .offsetX)
        try c.encodeIfPresent(box.offsetY, forKey: .offsetY)
        try c.encodeIfPresent(box.action, forKey: .action)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let type = try c.decode(String.self, forKey: .type)
        let showIn = try c.decodeIfPresent([WidgetFamilySize].self, forKey: .showIn)
        self.showIn = showIn

        switch type {
        case "vStack":
            self.kind = .vStack(
                spacing: try c.decodeIfPresent(Double.self, forKey: .spacing),
                align: try c.decodeIfPresent(StackAlign.self, forKey: .align),
                surface: try c.decodeIfPresent(ColorToken.self, forKey: .surface),
                box: try Self.decodeBox(c),
                children: try c.decode([WidgetNode].self, forKey: .children)
            )
        case "hStack":
            self.kind = .hStack(
                spacing: try c.decodeIfPresent(Double.self, forKey: .spacing),
                surface: try c.decodeIfPresent(ColorToken.self, forKey: .surface),
                box: try Self.decodeBox(c),
                children: try c.decode([WidgetNode].self, forKey: .children)
            )
        case "zStack":
            self.kind = .zStack(
                align: try c.decodeIfPresent(StackAlign.self, forKey: .align),
                anchor: try c.decodeIfPresent(ZStackAnchor.self, forKey: .anchor),
                surface: try c.decodeIfPresent(ColorToken.self, forKey: .surface),
                box: try Self.decodeBox(c),
                children: try c.decode([WidgetNode].self, forKey: .children)
            )
        case "grid":
            self.kind = .grid(
                columns: try c.decode(Int.self, forKey: .columns),
                spacing: try c.decodeIfPresent(Double.self, forKey: .spacing),
                box: try Self.decodeBox(c),
                children: try c.decode([WidgetNode].self, forKey: .children)
            )
        case "spacer":
            self.kind = .spacer
        case "divider":
            self.kind = .divider(
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color),
                opacity: try c.decodeIfPresent(Double.self, forKey: .opacity)
            )
        case "shape":
            self.kind = .shape(
                kind: try c.decode(ShapeKindToken.self, forKey: .kind),
                width: try c.decodeIfPresent(Double.self, forKey: .width),
                height: try c.decodeIfPresent(Double.self, forKey: .height),
                cornerRadius: try c.decodeIfPresent(Double.self, forKey: .cornerRadius),
                fill: try c.decodeIfPresent(ColorToken.self, forKey: .fill),
                fillEnd: try c.decodeIfPresent(ColorToken.self, forKey: .fillEnd),
                gradientDirection: try c.decodeIfPresent(GradientDirectionToken.self, forKey: .gradientDirection),
                stroke: try c.decodeIfPresent(ColorToken.self, forKey: .stroke),
                strokeWidth: try c.decodeIfPresent(Double.self, forKey: .strokeWidth),
                opacity: try c.decodeIfPresent(Double.self, forKey: .opacity),
                offsetX: try c.decodeIfPresent(Double.self, forKey: .offsetX),
                offsetY: try c.decodeIfPresent(Double.self, forKey: .offsetY)
            )
        case "path":
            self.kind = .path(
                d: try c.decode(String.self, forKey: .d),
                viewBox: try c.decode([Double].self, forKey: .viewBox),
                width: try c.decodeIfPresent(Double.self, forKey: .width),
                height: try c.decodeIfPresent(Double.self, forKey: .height),
                fill: try c.decodeIfPresent(ColorToken.self, forKey: .fill),
                fillEnd: try c.decodeIfPresent(ColorToken.self, forKey: .fillEnd),
                gradientDirection: try c.decodeIfPresent(GradientDirectionToken.self, forKey: .gradientDirection),
                stroke: try c.decodeIfPresent(ColorToken.self, forKey: .stroke),
                strokeWidth: try c.decodeIfPresent(Double.self, forKey: .strokeWidth),
                opacity: try c.decodeIfPresent(Double.self, forKey: .opacity),
                offsetX: try c.decodeIfPresent(Double.self, forKey: .offsetX),
                offsetY: try c.decodeIfPresent(Double.self, forKey: .offsetY)
            )
        case "icon":
            self.kind = .icon(
                name: try c.decode(String.self, forKey: .name),
                size: try c.decodeIfPresent(Double.self, forKey: .size),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color),
                chip: try c.decodeIfPresent(Bool.self, forKey: .chip),
                opacity: try c.decodeIfPresent(Double.self, forKey: .opacity),
                offsetX: try c.decodeIfPresent(Double.self, forKey: .offsetX),
                offsetY: try c.decodeIfPresent(Double.self, forKey: .offsetY)
            )
        case "image":
            self.kind = .image(
                url: try c.decode(String.self, forKey: .url),
                width: try c.decodeIfPresent(Double.self, forKey: .width),
                height: try c.decodeIfPresent(Double.self, forKey: .height),
                cornerRadius: try c.decodeIfPresent(Double.self, forKey: .cornerRadius),
                fit: try c.decodeIfPresent(ImageContentMode.self, forKey: .fit),
                circular: try c.decodeIfPresent(Bool.self, forKey: .circular),
                fallbackIcon: try c.decodeIfPresent(String.self, forKey: .fallbackIcon),
                opacity: try c.decodeIfPresent(Double.self, forKey: .opacity)
            )
        case "qrCode":
            self.kind = .qrCode(
                content: try c.decode(String.self, forKey: .content),
                size: try c.decodeIfPresent(Double.self, forKey: .size),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "mapSnapshot":
            self.kind = .mapSnapshot(
                latitude: try c.decode(CoordOperand.self, forKey: .latitude),
                longitude: try c.decode(CoordOperand.self, forKey: .longitude),
                label: try c.decodeIfPresent(String.self, forKey: .label),
                width: try c.decodeIfPresent(Double.self, forKey: .width),
                height: try c.decodeIfPresent(Double.self, forKey: .height),
                cornerRadius: try c.decodeIfPresent(Double.self, forKey: .cornerRadius)
            )
        case "text":
            self.kind = .text(
                content: try c.decode(String.self, forKey: .content),
                style: try c.decode(TextStyleToken.self, forKey: .style),
                maxLines: try c.decodeIfPresent(Int.self, forKey: .maxLines),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color),
                overrides: TextOverrides(
                    size: try c.decodeIfPresent(Double.self, forKey: .size),
                    weight: try c.decodeIfPresent(FontWeightToken.self, forKey: .weight),
                    align: try c.decodeIfPresent(StackAlign.self, forKey: .align),
                    uppercase: try c.decodeIfPresent(Bool.self, forKey: .uppercase),
                    font: try c.decodeIfPresent(FontToken.self, forKey: .font),
                    opacity: try c.decodeIfPresent(Double.self, forKey: .opacity),
                    offsetX: try c.decodeIfPresent(Double.self, forKey: .offsetX),
                    offsetY: try c.decodeIfPresent(Double.self, forKey: .offsetY)
                )
            )
        case "badge":
            self.kind = .badge(
                label: try c.decode(String.self, forKey: .label),
                color: try c.decode(ColorToken.self, forKey: .color)
            )
        case "deltaBadge":
            self.kind = .deltaBadge(
                value: try c.decode(String.self, forKey: .value),
                suffix: try c.decodeIfPresent(String.self, forKey: .suffix),
                positiveColor: try c.decodeIfPresent(ColorToken.self, forKey: .positiveColor),
                negativeColor: try c.decodeIfPresent(ColorToken.self, forKey: .negativeColor)
            )
        case "bulletList":
            self.kind = .bulletList(
                items: try c.decode(String.self, forKey: .items),
                fallback: try c.decodeIfPresent([String].self, forKey: .fallback)
            )
        case "dotMatrix":
            self.kind = .dotMatrix(
                dots: try c.decode(Int.self, forKey: .dots),
                value: try c.decode(String.self, forKey: .value),
                goal: try c.decode(NumOperand.self, forKey: .goal),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "progressBar":
            self.kind = .progressBar(
                value: try c.decode(String.self, forKey: .value),
                goal: try c.decode(NumOperand.self, forKey: .goal),
                label: try c.decodeIfPresent(String.self, forKey: .label),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "progressRing":
            self.kind = .progressRing(
                value: try c.decode(String.self, forKey: .value),
                goal: try c.decode(NumOperand.self, forKey: .goal),
                unit: try c.decodeIfPresent(String.self, forKey: .unit),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "activityRings":
            self.kind = .activityRings(
                rings: try c.decode([ActivityRingItem].self, forKey: .rings),
                size: try c.decodeIfPresent(Double.self, forKey: .size)
            )
        case "gauge":
            self.kind = .gauge(
                value: try c.decode(String.self, forKey: .value),
                min: try c.decodeIfPresent(Double.self, forKey: .min),
                max: try c.decode(Double.self, forKey: .max),
                label: try c.decodeIfPresent(String.self, forKey: .label),
                unit: try c.decodeIfPresent(String.self, forKey: .unit),
                style: try c.decodeIfPresent(GaugeDisplayStyle.self, forKey: .style),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "barChart":
            self.kind = .barChart(
                values: try c.decode(String.self, forKey: .values),
                labels: try c.decodeIfPresent(String.self, forKey: .labels),
                maxBars: try c.decodeIfPresent(Int.self, forKey: .maxBars),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color),
                highlightColor: try c.decodeIfPresent(ColorToken.self, forKey: .highlightColor),
                barColors: try c.decodeIfPresent([ColorToken].self, forKey: .barColors)
            )
        case "sparkline":
            self.kind = .sparkline(
                values: try c.decode(String.self, forKey: .values),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color),
                filled: try c.decodeIfPresent(Bool.self, forKey: .filled),
                height: try c.decodeIfPresent(Double.self, forKey: .height)
            )
        case "heatmap":
            self.kind = .heatmap(
                values: try c.decode(String.self, forKey: .values),
                columns: try c.decode(Int.self, forKey: .columns),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color),
                maxIntensity: try c.decodeIfPresent(Double.self, forKey: .maxIntensity)
            )
        case "stackedBar":
            self.kind = .stackedBar(
                segments: try c.decode([StackedBarSegment].self, forKey: .segments),
                height: try c.decodeIfPresent(Double.self, forKey: .height),
                legend: try c.decodeIfPresent(Bool.self, forKey: .legend)
            )
        case "weekStrip":
            self.kind = .weekStrip(
                highlightedDays: try c.decodeIfPresent(String.self, forKey: .highlightedDays),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "miniCalendar":
            self.kind = .miniCalendar(
                highlightedDays: try c.decodeIfPresent(String.self, forKey: .highlightedDays),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "relativeDate":
            self.kind = .relativeDate(
                date: try c.decode(String.self, forKey: .date),
                style: try c.decodeIfPresent(RelativeDateStyle.self, forKey: .style),
                fallback: try c.decodeIfPresent(String.self, forKey: .fallback),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "scoreGrid":
            self.kind = .scoreGrid(
                left: try c.decode(ScoreTileSpec.self, forKey: .left),
                right: try c.decode(ScoreTileSpec.self, forKey: .right)
            )
        case "checklist":
            self.kind = .checklist(
                items: try c.decode(String.self, forKey: .items),
                checkedColor: try c.decodeIfPresent(ColorToken.self, forKey: .checkedColor)
            )
        case "actionButton":
            self.kind = .actionButton(
                label: try c.decode(String.self, forKey: .label),
                tone: try c.decodeIfPresent(ButtonTone.self, forKey: .tone),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color),
                action: try c.decode(WidgetAction.self, forKey: .action)
            )
        case "toggleButton":
            self.kind = .toggleButton(
                label: try c.decode(String.self, forKey: .label),
                value: try c.decode(String.self, forKey: .value),
                onLabel: try c.decodeIfPresent(String.self, forKey: .onLabel),
                offLabel: try c.decodeIfPresent(String.self, forKey: .offLabel),
                onColor: try c.decodeIfPresent(ColorToken.self, forKey: .onColor),
                offColor: try c.decodeIfPresent(ColorToken.self, forKey: .offColor),
                icon: try c.decodeIfPresent(String.self, forKey: .icon)
            )
        case "stepper":
            self.kind = .stepper(
                value: try c.decode(String.self, forKey: .value),
                label: try c.decodeIfPresent(String.self, forKey: .label),
                step: try c.decode(Double.self, forKey: .step),
                unit: try c.decodeIfPresent(String.self, forKey: .unit),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "quickAddRow":
            self.kind = .quickAddRow(
                value: try c.decode(String.self, forKey: .value),
                amounts: try c.decode([Double].self, forKey: .amounts),
                unit: try c.decodeIfPresent(String.self, forKey: .unit),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "statePicker":
            self.kind = .statePicker(
                value: try c.decode(String.self, forKey: .value),
                color: try c.decodeIfPresent(ColorToken.self, forKey: .color)
            )
        case "when":
            self.kind = .when(
                condition: try c.decode(WidgetExpr.self, forKey: .condition),
                show: try c.decode(WidgetNode.self, forKey: .show),
                otherwise: try c.decodeIfPresent(WidgetNode.self, forKey: .otherwise)
            )
        default:
            self.kind = .unknown(type: type)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(showIn, forKey: .showIn)

        switch kind {
        case .vStack(let spacing, let align, let surface, let box, let children):
            try c.encode("vStack", forKey: .type)
            try c.encodeIfPresent(spacing, forKey: .spacing)
            try c.encodeIfPresent(align, forKey: .align)
            try c.encodeIfPresent(surface, forKey: .surface)
            try Self.encodeBox(box, into: &c)
            try c.encode(children, forKey: .children)
        case .hStack(let spacing, let surface, let box, let children):
            try c.encode("hStack", forKey: .type)
            try c.encodeIfPresent(spacing, forKey: .spacing)
            try c.encodeIfPresent(surface, forKey: .surface)
            try Self.encodeBox(box, into: &c)
            try c.encode(children, forKey: .children)
        case .zStack(let align, let anchor, let surface, let box, let children):
            try c.encode("zStack", forKey: .type)
            try c.encodeIfPresent(align, forKey: .align)
            try c.encodeIfPresent(anchor, forKey: .anchor)
            try c.encodeIfPresent(surface, forKey: .surface)
            try Self.encodeBox(box, into: &c)
            try c.encode(children, forKey: .children)
        case .grid(let columns, let spacing, let box, let children):
            try c.encode("grid", forKey: .type)
            try c.encode(columns, forKey: .columns)
            try c.encodeIfPresent(spacing, forKey: .spacing)
            try Self.encodeBox(box, into: &c)
            try c.encode(children, forKey: .children)
        case .spacer:
            try c.encode("spacer", forKey: .type)
        case .divider(let color, let opacity):
            try c.encode("divider", forKey: .type)
            try c.encodeIfPresent(color, forKey: .color)
            try c.encodeIfPresent(opacity, forKey: .opacity)
        case .shape(let kind, let width, let height, let cornerRadius, let fill, let fillEnd, let gradientDirection, let stroke, let strokeWidth, let opacity, let offsetX, let offsetY):
            try c.encode("shape", forKey: .type)
            try c.encode(kind, forKey: .kind)
            try c.encodeIfPresent(width, forKey: .width)
            try c.encodeIfPresent(height, forKey: .height)
            try c.encodeIfPresent(cornerRadius, forKey: .cornerRadius)
            try c.encodeIfPresent(fill, forKey: .fill)
            try c.encodeIfPresent(fillEnd, forKey: .fillEnd)
            try c.encodeIfPresent(gradientDirection, forKey: .gradientDirection)
            try c.encodeIfPresent(stroke, forKey: .stroke)
            try c.encodeIfPresent(strokeWidth, forKey: .strokeWidth)
            try c.encodeIfPresent(opacity, forKey: .opacity)
            try c.encodeIfPresent(offsetX, forKey: .offsetX)
            try c.encodeIfPresent(offsetY, forKey: .offsetY)
        case .path(let d, let viewBox, let width, let height, let fill, let fillEnd, let gradientDirection, let stroke, let strokeWidth, let opacity, let offsetX, let offsetY):
            try c.encode("path", forKey: .type)
            try c.encode(d, forKey: .d)
            try c.encode(viewBox, forKey: .viewBox)
            try c.encodeIfPresent(width, forKey: .width)
            try c.encodeIfPresent(height, forKey: .height)
            try c.encodeIfPresent(fill, forKey: .fill)
            try c.encodeIfPresent(fillEnd, forKey: .fillEnd)
            try c.encodeIfPresent(gradientDirection, forKey: .gradientDirection)
            try c.encodeIfPresent(stroke, forKey: .stroke)
            try c.encodeIfPresent(strokeWidth, forKey: .strokeWidth)
            try c.encodeIfPresent(opacity, forKey: .opacity)
            try c.encodeIfPresent(offsetX, forKey: .offsetX)
            try c.encodeIfPresent(offsetY, forKey: .offsetY)
        case .icon(let name, let size, let color, let chip, let opacity, let offsetX, let offsetY):
            try c.encode("icon", forKey: .type)
            try c.encode(name, forKey: .name)
            try c.encodeIfPresent(size, forKey: .size)
            try c.encodeIfPresent(color, forKey: .color)
            try c.encodeIfPresent(chip, forKey: .chip)
            try c.encodeIfPresent(opacity, forKey: .opacity)
            try c.encodeIfPresent(offsetX, forKey: .offsetX)
            try c.encodeIfPresent(offsetY, forKey: .offsetY)
        case .image(let url, let width, let height, let cornerRadius, let fit, let circular, let fallbackIcon, let opacity):
            try c.encode("image", forKey: .type)
            try c.encode(url, forKey: .url)
            try c.encodeIfPresent(width, forKey: .width)
            try c.encodeIfPresent(height, forKey: .height)
            try c.encodeIfPresent(cornerRadius, forKey: .cornerRadius)
            try c.encodeIfPresent(fit, forKey: .fit)
            try c.encodeIfPresent(circular, forKey: .circular)
            try c.encodeIfPresent(fallbackIcon, forKey: .fallbackIcon)
            try c.encodeIfPresent(opacity, forKey: .opacity)
        case .qrCode(let content, let size, let color):
            try c.encode("qrCode", forKey: .type)
            try c.encode(content, forKey: .content)
            try c.encodeIfPresent(size, forKey: .size)
            try c.encodeIfPresent(color, forKey: .color)
        case .mapSnapshot(let latitude, let longitude, let label, let width, let height, let cornerRadius):
            try c.encode("mapSnapshot", forKey: .type)
            try c.encode(latitude, forKey: .latitude)
            try c.encode(longitude, forKey: .longitude)
            try c.encodeIfPresent(label, forKey: .label)
            try c.encodeIfPresent(width, forKey: .width)
            try c.encodeIfPresent(height, forKey: .height)
            try c.encodeIfPresent(cornerRadius, forKey: .cornerRadius)
        case .text(let content, let style, let maxLines, let color, let overrides):
            try c.encode("text", forKey: .type)
            try c.encode(content, forKey: .content)
            try c.encode(style, forKey: .style)
            try c.encodeIfPresent(maxLines, forKey: .maxLines)
            try c.encodeIfPresent(color, forKey: .color)
            try c.encodeIfPresent(overrides.size, forKey: .size)
            try c.encodeIfPresent(overrides.weight, forKey: .weight)
            try c.encodeIfPresent(overrides.align, forKey: .align)
            try c.encodeIfPresent(overrides.uppercase, forKey: .uppercase)
            try c.encodeIfPresent(overrides.font, forKey: .font)
            try c.encodeIfPresent(overrides.opacity, forKey: .opacity)
            try c.encodeIfPresent(overrides.offsetX, forKey: .offsetX)
            try c.encodeIfPresent(overrides.offsetY, forKey: .offsetY)
        case .badge(let label, let color):
            try c.encode("badge", forKey: .type)
            try c.encode(label, forKey: .label)
            try c.encode(color, forKey: .color)
        case .deltaBadge(let value, let suffix, let positiveColor, let negativeColor):
            try c.encode("deltaBadge", forKey: .type)
            try c.encode(value, forKey: .value)
            try c.encodeIfPresent(suffix, forKey: .suffix)
            try c.encodeIfPresent(positiveColor, forKey: .positiveColor)
            try c.encodeIfPresent(negativeColor, forKey: .negativeColor)
        case .bulletList(let items, let fallback):
            try c.encode("bulletList", forKey: .type)
            try c.encode(items, forKey: .items)
            try c.encodeIfPresent(fallback, forKey: .fallback)
        case .dotMatrix(let dots, let value, let goal, let color):
            try c.encode("dotMatrix", forKey: .type)
            try c.encode(dots, forKey: .dots)
            try c.encode(value, forKey: .value)
            try c.encode(goal, forKey: .goal)
            try c.encodeIfPresent(color, forKey: .color)
        case .progressBar(let value, let goal, let label, let color):
            try c.encode("progressBar", forKey: .type)
            try c.encode(value, forKey: .value)
            try c.encode(goal, forKey: .goal)
            try c.encodeIfPresent(label, forKey: .label)
            try c.encodeIfPresent(color, forKey: .color)
        case .progressRing(let value, let goal, let unit, let color):
            try c.encode("progressRing", forKey: .type)
            try c.encode(value, forKey: .value)
            try c.encode(goal, forKey: .goal)
            try c.encodeIfPresent(unit, forKey: .unit)
            try c.encodeIfPresent(color, forKey: .color)
        case .activityRings(let rings, let size):
            try c.encode("activityRings", forKey: .type)
            try c.encode(rings, forKey: .rings)
            try c.encodeIfPresent(size, forKey: .size)
        case .gauge(let value, let minVal, let maxVal, let label, let unit, let style, let color):
            try c.encode("gauge", forKey: .type)
            try c.encode(value, forKey: .value)
            try c.encodeIfPresent(minVal, forKey: .min)
            try c.encode(maxVal, forKey: .max)
            try c.encodeIfPresent(label, forKey: .label)
            try c.encodeIfPresent(unit, forKey: .unit)
            try c.encodeIfPresent(style, forKey: .style)
            try c.encodeIfPresent(color, forKey: .color)
        case .barChart(let values, let labels, let maxBars, let color, let highlightColor, let barColors):
            try c.encode("barChart", forKey: .type)
            try c.encode(values, forKey: .values)
            try c.encodeIfPresent(labels, forKey: .labels)
            try c.encodeIfPresent(maxBars, forKey: .maxBars)
            try c.encodeIfPresent(color, forKey: .color)
            try c.encodeIfPresent(highlightColor, forKey: .highlightColor)
            try c.encodeIfPresent(barColors, forKey: .barColors)
        case .sparkline(let values, let color, let filled, let height):
            try c.encode("sparkline", forKey: .type)
            try c.encode(values, forKey: .values)
            try c.encodeIfPresent(color, forKey: .color)
            try c.encodeIfPresent(filled, forKey: .filled)
            try c.encodeIfPresent(height, forKey: .height)
        case .heatmap(let values, let columns, let color, let maxIntensity):
            try c.encode("heatmap", forKey: .type)
            try c.encode(values, forKey: .values)
            try c.encode(columns, forKey: .columns)
            try c.encodeIfPresent(color, forKey: .color)
            try c.encodeIfPresent(maxIntensity, forKey: .maxIntensity)
        case .stackedBar(let segments, let height, let legend):
            try c.encode("stackedBar", forKey: .type)
            try c.encode(segments, forKey: .segments)
            try c.encodeIfPresent(height, forKey: .height)
            try c.encodeIfPresent(legend, forKey: .legend)
        case .weekStrip(let highlightedDays, let color):
            try c.encode("weekStrip", forKey: .type)
            try c.encodeIfPresent(highlightedDays, forKey: .highlightedDays)
            try c.encodeIfPresent(color, forKey: .color)
        case .miniCalendar(let highlightedDays, let color):
            try c.encode("miniCalendar", forKey: .type)
            try c.encodeIfPresent(highlightedDays, forKey: .highlightedDays)
            try c.encodeIfPresent(color, forKey: .color)
        case .relativeDate(let date, let style, let fallback, let color):
            try c.encode("relativeDate", forKey: .type)
            try c.encode(date, forKey: .date)
            try c.encodeIfPresent(style, forKey: .style)
            try c.encodeIfPresent(fallback, forKey: .fallback)
            try c.encodeIfPresent(color, forKey: .color)
        case .scoreGrid(let left, let right):
            try c.encode("scoreGrid", forKey: .type)
            try c.encode(left, forKey: .left)
            try c.encode(right, forKey: .right)
        case .checklist(let items, let checkedColor):
            try c.encode("checklist", forKey: .type)
            try c.encode(items, forKey: .items)
            try c.encodeIfPresent(checkedColor, forKey: .checkedColor)
        case .actionButton(let label, let tone, let color, let action):
            try c.encode("actionButton", forKey: .type)
            try c.encode(label, forKey: .label)
            try c.encodeIfPresent(tone, forKey: .tone)
            try c.encodeIfPresent(color, forKey: .color)
            try c.encode(action, forKey: .action)
        case .toggleButton(let label, let value, let onLabel, let offLabel, let onColor, let offColor, let icon):
            try c.encode("toggleButton", forKey: .type)
            try c.encode(label, forKey: .label)
            try c.encode(value, forKey: .value)
            try c.encodeIfPresent(onLabel, forKey: .onLabel)
            try c.encodeIfPresent(offLabel, forKey: .offLabel)
            try c.encodeIfPresent(onColor, forKey: .onColor)
            try c.encodeIfPresent(offColor, forKey: .offColor)
            try c.encodeIfPresent(icon, forKey: .icon)
        case .stepper(let value, let label, let step, let unit, let color):
            try c.encode("stepper", forKey: .type)
            try c.encode(value, forKey: .value)
            try c.encodeIfPresent(label, forKey: .label)
            try c.encode(step, forKey: .step)
            try c.encodeIfPresent(unit, forKey: .unit)
            try c.encodeIfPresent(color, forKey: .color)
        case .quickAddRow(let value, let amounts, let unit, let color):
            try c.encode("quickAddRow", forKey: .type)
            try c.encode(value, forKey: .value)
            try c.encode(amounts, forKey: .amounts)
            try c.encodeIfPresent(unit, forKey: .unit)
            try c.encodeIfPresent(color, forKey: .color)
        case .statePicker(let value, let color):
            try c.encode("statePicker", forKey: .type)
            try c.encode(value, forKey: .value)
            try c.encodeIfPresent(color, forKey: .color)
        case .when(let condition, let show, let otherwise):
            try c.encode("when", forKey: .type)
            try c.encode(condition, forKey: .condition)
            try c.encode(show, forKey: .show)
            try c.encodeIfPresent(otherwise, forKey: .otherwise)
        case .unknown(let type):
            try c.encode(type, forKey: .type)
        }
    }

    // MARK: - Convenience Factories

    public static let spacer = WidgetNode(kind: .spacer)
    public static let divider = WidgetNode(kind: .divider())

    public static func vStack(spacing: Double? = nil, align: StackAlign? = nil, surface: ColorToken? = nil, children: [WidgetNode], showIn: [WidgetFamilySize]? = nil) -> WidgetNode {
        WidgetNode(kind: .vStack(spacing: spacing, align: align, surface: surface, box: ContainerBoxStyle(), children: children), showIn: showIn)
    }
    public static func hStack(spacing: Double? = nil, surface: ColorToken? = nil, children: [WidgetNode], showIn: [WidgetFamilySize]? = nil) -> WidgetNode {
        WidgetNode(kind: .hStack(spacing: spacing, surface: surface, box: ContainerBoxStyle(), children: children), showIn: showIn)
    }
    public static func text(_ content: String, style: TextStyleToken, maxLines: Int? = nil, color: ColorToken? = nil, showIn: [WidgetFamilySize]? = nil) -> WidgetNode {
        WidgetNode(kind: .text(content: content, style: style, maxLines: maxLines, color: color, overrides: TextOverrides()), showIn: showIn)
    }
    public static func icon(_ name: String, size: Double? = nil, color: ColorToken? = nil, chip: Bool? = nil, showIn: [WidgetFamilySize]? = nil) -> WidgetNode {
        WidgetNode(kind: .icon(name: name, size: size, color: color, chip: chip), showIn: showIn)
    }
    public static func badge(_ label: String, color: ColorToken, showIn: [WidgetFamilySize]? = nil) -> WidgetNode {
        WidgetNode(kind: .badge(label: label, color: color), showIn: showIn)
    }
}
