import Foundation

// MARK: - Codable (strict flat discriminated union {"type": "..."})

extension WidgetNode: Codable {
    private enum Key: String, CodingKey {
        case type
        case vStack, hStack, zStack, spacer, text, badge, bulletList, dotMatrix, progressRing, scoreGrid, checklist, actionButton
        case icon, divider, progressBar, barChart, relativeDate, familyFilter, grid
        case image, qrCode, mapSnapshot, sparkline, gauge, activityRings, heatmap, stackedBar, deltaBadge, weekStrip, miniCalendar
        case component, when, toggleButton, stepper, quickAddRow, statePicker, refreshButton
    }
    private struct VStackPayload: Codable { var type: String?; var spacing: Double?; var alignment: String?; var surfaceColor: ColorToken?; var children: [WidgetNode]? }
    private struct HStackPayload: Codable { var type: String?; var spacing: Double?; var surfaceColor: ColorToken?; var children: [WidgetNode]? }
    private struct ZStackPayload: Codable { var type: String?; var alignment: String?; var surfaceColor: ColorToken?; var children: [WidgetNode]? }
    private struct TextPayload: Codable { var type: String?; var content: String?; var style: TextStyleToken?; var maxLines: Int?; var bindKey: String?; var color: ColorToken? }
    private struct BadgePayload: Codable { var type: String?; var label: String; var color: ColorToken?; var bindKey: String? }
    private struct BulletPayload: Codable { var type: String?; var bindKey: String; var fallbackItems: [String]? }
    private struct DotPayload: Codable { var type: String?; var totalDots: Int; var completedBindKey: String; var totalBindKey: String; var color: ColorToken? }
    private struct RingPayload: Codable { var type: String?; var valueBindKey: String; var goalBindKey: String; var unitLabel: String?; var color: ColorToken? }
    private struct ScorePayload: Codable { var type: String?; var left: ScoreTileSpec; var right: ScoreTileSpec }
    private struct ChecklistPayload: Codable { var type: String?; var itemsBindKey: String?; var checkedColor: ColorToken? }
    private struct ButtonPayload: Codable { var type: String?; var label: String; var style: ButtonTone?; var color: ColorToken?; var action: WidgetAction }
    private struct IconPayload: Codable { var type: String?; var sfSymbol: String; var size: Double?; var color: ColorToken?; var chip: Bool? }
    private struct ProgressBarPayload: Codable { var type: String?; var valueBindKey: String; var goalBindKey: String; var label: String?; var color: ColorToken? }
    private struct BarChartPayload: Codable { var type: String?; var valuesBindKey: String; var labelsBindKey: String?; var maxBars: Int?; var color: ColorToken?; var highlightColor: ColorToken?; var barColors: [ColorToken]? }
    private struct RelativeDatePayload: Codable { var type: String?; var timestampBindKey: String; var style: RelativeDateStyle?; var fallbackText: String?; var color: ColorToken? }
    private struct FamilyFilterPayload: Codable { var type: String?; var families: [WidgetFamilySize]; var child: WidgetNode }
    private struct GridPayload: Codable { var type: String?; var columns: Int; var spacing: Double?; var children: [WidgetNode]? }
    private struct ImagePayload: Codable { var type: String?; var urlBindKey: String?; var url: String?; var width: Double?; var height: Double?; var cornerRadius: Double?; var contentMode: ImageContentMode?; var circular: Bool?; var fallbackSymbol: String? }
    private struct QRPayload: Codable { var type: String?; var content: String?; var bindKey: String?; var size: Double?; var color: ColorToken? }
    private struct MapPayload: Codable { var type: String?; var latBindKey: String?; var lonBindKey: String?; var latitude: Double?; var longitude: Double?; var label: String?; var width: Double?; var height: Double?; var cornerRadius: Double? }
    private struct SparklinePayload: Codable { var type: String?; var valuesBindKey: String; var color: ColorToken?; var filled: Bool?; var height: Double? }
    private struct GaugePayload: Codable { var type: String?; var valueBindKey: String; var minValue: Double?; var maxValue: Double?; var label: String?; var unitLabel: String?; var style: GaugeDisplayStyle?; var color: ColorToken? }
    private struct ActivityRingsPayload: Codable { var type: String?; var rings: [ActivityRingSpec]; var size: Double? }
    private struct HeatmapPayload: Codable { var type: String?; var valuesBindKey: String; var columns: Int?; var color: ColorToken?; var maxIntensity: Double? }
    private struct StackedBarPayload: Codable { var type: String?; var segments: [StackedBarSegmentSpec]; var height: Double?; var showLegend: Bool? }
    private struct DeltaBadgePayload: Codable { var type: String?; var valueBindKey: String; var suffix: String?; var positiveColor: ColorToken?; var negativeColor: ColorToken? }
    private struct CalendarStripPayload: Codable { var type: String?; var highlightedDaysBindKey: String?; var color: ColorToken? }
    private struct ComponentPayload: Codable { var type: String?; var name: String }
    private struct WhenPayload: Codable { var type: String?; var condition: WidgetExpression; var show: WidgetNode; var otherwise: WidgetNode? }
    private struct ToggleButtonPayload: Codable { var type: String?; var label: String; var stateKey: String; var onLabel: String?; var offLabel: String?; var onColor: ColorToken?; var offColor: ColorToken?; var icon: String? }
    private struct StepperPayload: Codable { var type: String?; var counterKey: String; var label: String?; var step: Double?; var minValue: Double?; var maxValue: Double?; var unitLabel: String?; var color: ColorToken? }
    private struct QuickAddRowPayload: Codable { var type: String?; var counterKey: String; var amounts: [Double]; var unitLabel: String?; var maxValue: Double?; var color: ColorToken? }
    private struct StatePickerPayload: Codable { var type: String?; var stateKey: String; var options: [String]; var color: ColorToken? }
    private struct RefreshButtonPayload: Codable { var type: String?; var label: String?; var color: ColorToken? }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        let typeName = try c.decode(String.self, forKey: .type)
        guard let kind = Key(rawValue: typeName), kind != .type else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown WidgetNode type '\(typeName)'"))
        }
        let s = try decoder.singleValueContainer()
        switch kind {
        case .vStack:
            let p = try s.decode(VStackPayload.self)
            self = .vStack(spacing: p.spacing, alignment: p.alignment, surfaceColor: p.surfaceColor, children: p.children ?? [])
        case .hStack:
            let p = try s.decode(HStackPayload.self)
            self = .hStack(spacing: p.spacing, surfaceColor: p.surfaceColor, children: p.children ?? [])
        case .zStack:
            let p = try s.decode(ZStackPayload.self)
            self = .zStack(alignment: p.alignment, surfaceColor: p.surfaceColor, children: p.children ?? [])
        case .spacer:
            self = .spacer
        case .text:
            let p = try s.decode(TextPayload.self)
            self = .text(content: p.content ?? "", style: p.style ?? .body, maxLines: p.maxLines, bindKey: p.bindKey, color: p.color)
        case .badge:
            let p = try s.decode(BadgePayload.self)
            self = .badge(label: p.label, color: p.color ?? .accent, bindKey: p.bindKey)
        case .bulletList:
            let p = try s.decode(BulletPayload.self)
            self = .bulletList(bindKey: p.bindKey, fallbackItems: p.fallbackItems ?? [])
        case .dotMatrix:
            let p = try s.decode(DotPayload.self)
            self = .dotMatrix(totalDots: p.totalDots, completedBindKey: p.completedBindKey, totalBindKey: p.totalBindKey, color: p.color)
        case .progressRing:
            let p = try s.decode(RingPayload.self)
            self = .progressRing(valueBindKey: p.valueBindKey, goalBindKey: p.goalBindKey, unitLabel: p.unitLabel ?? "", color: p.color)
        case .scoreGrid:
            let p = try s.decode(ScorePayload.self)
            self = .scoreGrid(left: p.left, right: p.right)
        case .checklist:
            let p = try s.decode(ChecklistPayload.self)
            self = .checklist(itemsBindKey: p.itemsBindKey ?? "tasks", checkedColor: p.checkedColor)
        case .actionButton:
            let p = try s.decode(ButtonPayload.self)
            self = .actionButton(label: p.label, style: p.style ?? .primary, color: p.color, action: p.action)
        case .icon:
            let p = try s.decode(IconPayload.self)
            self = .icon(sfSymbol: p.sfSymbol, size: p.size, color: p.color, chip: p.chip ?? false)
        case .divider:
            self = .divider
        case .progressBar:
            let p = try s.decode(ProgressBarPayload.self)
            self = .progressBar(valueBindKey: p.valueBindKey, goalBindKey: p.goalBindKey, label: p.label, color: p.color)
        case .barChart:
            let p = try s.decode(BarChartPayload.self)
            self = .barChart(valuesBindKey: p.valuesBindKey, labelsBindKey: p.labelsBindKey, maxBars: p.maxBars, color: p.color, highlightColor: p.highlightColor, barColors: p.barColors)
        case .relativeDate:
            let p = try s.decode(RelativeDatePayload.self)
            self = .relativeDate(timestampBindKey: p.timestampBindKey, style: p.style ?? .relative, fallbackText: p.fallbackText, color: p.color)
        case .familyFilter:
            let p = try s.decode(FamilyFilterPayload.self)
            self = .familyFilter(families: p.families, child: p.child)
        case .grid:
            let p = try s.decode(GridPayload.self)
            self = .grid(columns: p.columns, spacing: p.spacing, children: p.children ?? [])
        case .image:
            let p = try s.decode(ImagePayload.self)
            self = .image(urlBindKey: p.urlBindKey, url: p.url, width: p.width, height: p.height, cornerRadius: p.cornerRadius, contentMode: p.contentMode ?? .fill, circular: p.circular ?? false, fallbackSymbol: p.fallbackSymbol)
        case .qrCode:
            let p = try s.decode(QRPayload.self)
            self = .qrCode(content: p.content ?? "", bindKey: p.bindKey, size: p.size, color: p.color)
        case .mapSnapshot:
            let p = try s.decode(MapPayload.self)
            self = .mapSnapshot(latBindKey: p.latBindKey, lonBindKey: p.lonBindKey, latitude: p.latitude, longitude: p.longitude, label: p.label, width: p.width, height: p.height, cornerRadius: p.cornerRadius)
        case .sparkline:
            let p = try s.decode(SparklinePayload.self)
            self = .sparkline(valuesBindKey: p.valuesBindKey, color: p.color, filled: p.filled ?? true, height: p.height)
        case .gauge:
            let p = try s.decode(GaugePayload.self)
            self = .gauge(valueBindKey: p.valueBindKey, minValue: p.minValue ?? 0, maxValue: p.maxValue ?? 100, label: p.label, unitLabel: p.unitLabel, style: p.style ?? .arc, color: p.color)
        case .activityRings:
            let p = try s.decode(ActivityRingsPayload.self)
            self = .activityRings(rings: p.rings, size: p.size)
        case .heatmap:
            let p = try s.decode(HeatmapPayload.self)
            self = .heatmap(valuesBindKey: p.valuesBindKey, columns: p.columns ?? 7, color: p.color, maxIntensity: p.maxIntensity)
        case .stackedBar:
            let p = try s.decode(StackedBarPayload.self)
            self = .stackedBar(segments: p.segments, height: p.height, showLegend: p.showLegend ?? true)
        case .deltaBadge:
            let p = try s.decode(DeltaBadgePayload.self)
            self = .deltaBadge(valueBindKey: p.valueBindKey, suffix: p.suffix, positiveColor: p.positiveColor, negativeColor: p.negativeColor)
        case .weekStrip:
            let p = try s.decode(CalendarStripPayload.self)
            self = .weekStrip(highlightedDaysBindKey: p.highlightedDaysBindKey, color: p.color)
        case .miniCalendar:
            let p = try s.decode(CalendarStripPayload.self)
            self = .miniCalendar(highlightedDaysBindKey: p.highlightedDaysBindKey, color: p.color)
        case .component:
            let p = try s.decode(ComponentPayload.self)
            self = .component(name: p.name)
        case .when:
            let p = try s.decode(WhenPayload.self)
            self = .when(condition: p.condition, show: p.show, otherwise: p.otherwise)
        case .toggleButton:
            let p = try s.decode(ToggleButtonPayload.self)
            self = .toggleButton(label: p.label, stateKey: p.stateKey, onLabel: p.onLabel, offLabel: p.offLabel, onColor: p.onColor, offColor: p.offColor, icon: p.icon)
        case .stepper:
            let p = try s.decode(StepperPayload.self)
            self = .stepper(counterKey: p.counterKey, label: p.label, step: p.step ?? 1, minValue: p.minValue, maxValue: p.maxValue, unitLabel: p.unitLabel, color: p.color)
        case .quickAddRow:
            let p = try s.decode(QuickAddRowPayload.self)
            self = .quickAddRow(counterKey: p.counterKey, amounts: p.amounts, unitLabel: p.unitLabel, maxValue: p.maxValue, color: p.color)
        case .statePicker:
            let p = try s.decode(StatePickerPayload.self)
            self = .statePicker(stateKey: p.stateKey, options: p.options, color: p.color)
        case .refreshButton:
            let p = try s.decode(RefreshButtonPayload.self)
            self = .refreshButton(label: p.label, color: p.color)
        case .type:
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid WidgetNode key"))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var s = encoder.singleValueContainer()
        switch self {
        case .vStack(let sp, let al, let sc, let ch):
            try s.encode(VStackPayload(type: "vStack", spacing: sp, alignment: al, surfaceColor: sc, children: ch))
        case .hStack(let sp, let sc, let ch):
            try s.encode(HStackPayload(type: "hStack", spacing: sp, surfaceColor: sc, children: ch))
        case .zStack(let al, let sc, let ch):
            try s.encode(ZStackPayload(type: "zStack", alignment: al, surfaceColor: sc, children: ch))
        case .spacer:
            var c = encoder.container(keyedBy: Key.self)
            try c.encode("spacer", forKey: .type)
        case .text(let ct, let st, let ml, let bk, let cl):
            try s.encode(TextPayload(type: "text", content: ct, style: st, maxLines: ml, bindKey: bk, color: cl))
        case .badge(let l, let cl, let bk):
            try s.encode(BadgePayload(type: "badge", label: l, color: cl, bindKey: bk))
        case .bulletList(let bk, let f):
            try s.encode(BulletPayload(type: "bulletList", bindKey: bk, fallbackItems: f))
        case .dotMatrix(let td, let cb, let tb, let cl):
            try s.encode(DotPayload(type: "dotMatrix", totalDots: td, completedBindKey: cb, totalBindKey: tb, color: cl))
        case .progressRing(let v, let g, let u, let cl):
            try s.encode(RingPayload(type: "progressRing", valueBindKey: v, goalBindKey: g, unitLabel: u, color: cl))
        case .scoreGrid(let l, let r):
            try s.encode(ScorePayload(type: "scoreGrid", left: l, right: r))
        case .checklist(let k, let cc):
            try s.encode(ChecklistPayload(type: "checklist", itemsBindKey: k, checkedColor: cc))
        case .actionButton(let l, let st, let cl, let a):
            try s.encode(ButtonPayload(type: "actionButton", label: l, style: st, color: cl, action: a))
        case .icon(let sym, let sz, let cl, let ch):
            try s.encode(IconPayload(type: "icon", sfSymbol: sym, size: sz, color: cl, chip: ch))
        case .divider:
            var c = encoder.container(keyedBy: Key.self)
            try c.encode("divider", forKey: .type)
        case .progressBar(let v, let g, let l, let cl):
            try s.encode(ProgressBarPayload(type: "progressBar", valueBindKey: v, goalBindKey: g, label: l, color: cl))
        case .barChart(let v, let l, let m, let cl, let hc, let bc):
            try s.encode(BarChartPayload(type: "barChart", valuesBindKey: v, labelsBindKey: l, maxBars: m, color: cl, highlightColor: hc, barColors: bc))
        case .relativeDate(let k, let st, let f, let cl):
            try s.encode(RelativeDatePayload(type: "relativeDate", timestampBindKey: k, style: st, fallbackText: f, color: cl))
        case .familyFilter(let f, let ch):
            try s.encode(FamilyFilterPayload(type: "familyFilter", families: f, child: ch))
        case .grid(let col, let sp, let ch):
            try s.encode(GridPayload(type: "grid", columns: col, spacing: sp, children: ch))
        case .image(let ub, let u, let w, let h, let cr, let cm, let circ, let fb):
            try s.encode(ImagePayload(type: "image", urlBindKey: ub, url: u, width: w, height: h, cornerRadius: cr, contentMode: cm, circular: circ, fallbackSymbol: fb))
        case .qrCode(let ct, let bk, let sz, let cl):
            try s.encode(QRPayload(type: "qrCode", content: ct, bindKey: bk, size: sz, color: cl))
        case .mapSnapshot(let latB, let lonB, let lat, let lon, let lbl, let w, let h, let cr):
            try s.encode(MapPayload(type: "mapSnapshot", latBindKey: latB, lonBindKey: lonB, latitude: lat, longitude: lon, label: lbl, width: w, height: h, cornerRadius: cr))
        case .sparkline(let vk, let cl, let fl, let h):
            try s.encode(SparklinePayload(type: "sparkline", valuesBindKey: vk, color: cl, filled: fl, height: h))
        case .gauge(let vk, let mn, let mx, let lbl, let unit, let st, let cl):
            try s.encode(GaugePayload(type: "gauge", valueBindKey: vk, minValue: mn, maxValue: mx, label: lbl, unitLabel: unit, style: st, color: cl))
        case .activityRings(let rings, let sz):
            try s.encode(ActivityRingsPayload(type: "activityRings", rings: rings, size: sz))
        case .heatmap(let vk, let col, let cl, let mx):
            try s.encode(HeatmapPayload(type: "heatmap", valuesBindKey: vk, columns: col, color: cl, maxIntensity: mx))
        case .stackedBar(let segs, let h, let sl):
            try s.encode(StackedBarPayload(type: "stackedBar", segments: segs, height: h, showLegend: sl))
        case .deltaBadge(let vk, let sf, let pc, let nc):
            try s.encode(DeltaBadgePayload(type: "deltaBadge", valueBindKey: vk, suffix: sf, positiveColor: pc, negativeColor: nc))
        case .weekStrip(let hk, let cl):
            try s.encode(CalendarStripPayload(type: "weekStrip", highlightedDaysBindKey: hk, color: cl))
        case .miniCalendar(let hk, let cl):
            try s.encode(CalendarStripPayload(type: "miniCalendar", highlightedDaysBindKey: hk, color: cl))
        case .component(let name):
            try s.encode(ComponentPayload(type: "component", name: name))
        case .when(let condition, let show, let otherwise):
            try s.encode(WhenPayload(type: "when", condition: condition, show: show, otherwise: otherwise))
        case .toggleButton(let lbl, let sk, let onL, let offL, let onC, let offC, let ic):
            try s.encode(ToggleButtonPayload(type: "toggleButton", label: lbl, stateKey: sk, onLabel: onL, offLabel: offL, onColor: onC, offColor: offC, icon: ic))
        case .stepper(let ck, let lbl, let st, let mn, let mx, let un, let cl):
            try s.encode(StepperPayload(type: "stepper", counterKey: ck, label: lbl, step: st, minValue: mn, maxValue: mx, unitLabel: un, color: cl))
        case .quickAddRow(let ck, let amts, let un, let mx, let cl):
            try s.encode(QuickAddRowPayload(type: "quickAddRow", counterKey: ck, amounts: amts, unitLabel: un, maxValue: mx, color: cl))
        case .statePicker(let sk, let opts, let cl):
            try s.encode(StatePickerPayload(type: "statePicker", stateKey: sk, options: opts, color: cl))
        case .refreshButton(let lbl, let cl):
            try s.encode(RefreshButtonPayload(type: "refreshButton", label: lbl, color: cl))
        }
    }
}

extension WidgetAction: Codable {
    private enum Key: String, CodingKey {
        case type
        case incrementCounter, undoCounter, toggleChecklistItem, openURL, openAskAI, confirmableWrite
        case toggleFlag, cycleState, setState, refreshData
    }
    private struct IncPayload: Codable { var type: String?; var counterKey: String; var step: Double?; var minValue: Double?; var maxValue: Double?; var wrapToZero: Bool? }
    private struct UndoPayload: Codable { var type: String?; var historyKey: String? }
    private struct TogglePayload: Codable { var type: String?; var itemsKey: String?; var itemIndex: Int }
    private struct URLPayload: Codable { var type: String?; var urlTemplate: String; var domainHost: String }
    private struct AskPayload: Codable { var type: String?; var widgetId: String? }
    private struct WritePayload: Codable { var type: String?; var actionId: String; var mcpToolName: String; var requiresTapAgain: Bool? }
    private struct FlagPayload: Codable { var type: String?; var flagKey: String }
    private struct CycleStatePayload: Codable { var type: String?; var stateKey: String; var options: [String] }
    private struct SetStatePayload: Codable { var type: String?; var stateKey: String; var value: String }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        let typeName = try c.decode(String.self, forKey: .type)
        guard let kind = Key(rawValue: typeName), kind != .type else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown WidgetAction type '\(typeName)'"))
        }
        let s = try decoder.singleValueContainer()
        switch kind {
        case .incrementCounter:
            let p = try s.decode(IncPayload.self)
            self = .incrementCounter(counterKey: p.counterKey, step: p.step ?? 1, minValue: p.minValue, maxValue: p.maxValue, wrapToZero: p.wrapToZero ?? false)
        case .undoCounter:
            let p = try s.decode(UndoPayload.self)
            self = .undoCounter(historyKey: p.historyKey ?? "undoStack")
        case .toggleChecklistItem:
            let p = try s.decode(TogglePayload.self)
            self = .toggleChecklistItem(itemsKey: p.itemsKey ?? "tasks", itemIndex: p.itemIndex)
        case .openURL:
            let p = try s.decode(URLPayload.self)
            self = .openURL(urlTemplate: p.urlTemplate, domainHost: p.domainHost)
        case .openAskAI:
            let p = try s.decode(AskPayload.self)
            self = .openAskAI(widgetId: p.widgetId ?? "")
        case .confirmableWrite:
            let p = try s.decode(WritePayload.self)
            self = .confirmableWrite(actionId: p.actionId, mcpToolName: p.mcpToolName, requiresTapAgain: p.requiresTapAgain ?? true)
        case .toggleFlag:
            let p = try s.decode(FlagPayload.self)
            self = .toggleFlag(flagKey: p.flagKey)
        case .cycleState:
            let p = try s.decode(CycleStatePayload.self)
            self = .cycleState(stateKey: p.stateKey, options: p.options)
        case .setState:
            let p = try s.decode(SetStatePayload.self)
            self = .setState(stateKey: p.stateKey, value: p.value)
        case .refreshData:
            self = .refreshData
        case .type:
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid WidgetAction key"))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var s = encoder.singleValueContainer()
        switch self {
        case .incrementCounter(let k, let st, let mn, let m, let w):
            try s.encode(IncPayload(type: "incrementCounter", counterKey: k, step: st, minValue: mn, maxValue: m, wrapToZero: w))
        case .undoCounter(let h):
            try s.encode(UndoPayload(type: "undoCounter", historyKey: h))
        case .toggleChecklistItem(let k, let i):
            try s.encode(TogglePayload(type: "toggleChecklistItem", itemsKey: k, itemIndex: i))
        case .openURL(let u, let d):
            try s.encode(URLPayload(type: "openURL", urlTemplate: u, domainHost: d))
        case .openAskAI(let id):
            try s.encode(AskPayload(type: "openAskAI", widgetId: id))
        case .confirmableWrite(let a, let m, let r):
            try s.encode(WritePayload(type: "confirmableWrite", actionId: a, mcpToolName: m, requiresTapAgain: r))
        case .toggleFlag(let k):
            try s.encode(FlagPayload(type: "toggleFlag", flagKey: k))
        case .cycleState(let k, let opts):
            try s.encode(CycleStatePayload(type: "cycleState", stateKey: k, options: opts))
        case .setState(let k, let val):
            try s.encode(SetStatePayload(type: "setState", stateKey: k, value: val))
        case .refreshData:
            var c = encoder.container(keyedBy: Key.self)
            try c.encode("refreshData", forKey: .type)
        }
    }
}
