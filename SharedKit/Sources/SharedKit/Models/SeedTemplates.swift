import Foundation

// LLD §4.3 — 4 canonical fixtures + 16 multi-color Gallery templates.
public enum SeedTemplates {

    // MARK: Fixture A — Meeting Prep (#1D4ED8 Cobalt -> Plum)
    public static var meetingJSON: String {
        let footer = "Calendar · Live"
        return """
    {"schemaVersion":2,"id":"w-meeting","title":"Meeting Prep","kind":"meeting","surfaceTheme":"cobalt","backgroundGradientTo":"plum","accentColor":"cyan","typographyScale":"normal","showProgress":true,"refreshPolicy":{"mode":"aiSummary","cadence":"autoIOS"},"dataSourceBindings":[{"sourceType":"eventKit","sourceId":"ns-cal","readOnly":true}],"allowedDomains":["meet.google.com"],"confirmWriteActions":true,"allowRoundedLocation":false,"pauseAfter7DaysInactive":true,"accessorySummary":{"title":"{inMinutes}","subtitle":"{meetingTitle}","sfSymbol":"calendar"},"rootNode":{"type":"vStack","spacing":6,"alignment":"leading","children":[{"type":"hStack","spacing":8,"children":[{"type":"text","content":"In 24m","style":"kicker","bindKey":"inMinutes","color":"cyan"},{"type":"spacer"},{"type":"actionButton","label":"Join","style":"whitePill","action":{"type":"openURL","urlTemplate":"https://meet.google.com/cedar-room","domainHost":"meet.google.com"}}]},{"type":"text","content":"Budget review","style":"headline","maxLines":1,"bindKey":"meetingTitle"},{"type":"bulletList","bindKey":"bullets","fallbackItems":["Bring Q1 numbers","Decide team offsite","Cedar + video"]},{"type":"text","content":"\(footer)","style":"caption","bindKey":"footerMeta","color":"muted"}]}}
    """
    }

    // MARK: Fixture B — Launch Countdown (#9F1239 Berry -> Plum)
    public static let launchJSON = """
    {"schemaVersion":2,"id":"w-launch","title":"Launch Countdown","kind":"launch","surfaceTheme":"berry","backgroundGradientTo":"plum","accentColor":"amber","typographyScale":"normal","showProgress":true,"refreshPolicy":{"mode":"local","cadence":"manualTap"},"dataSourceBindings":[{"sourceType":"local","readOnly":true}],"allowedDomains":[],"confirmWriteActions":true,"allowRoundedLocation":false,"pauseAfter7DaysInactive":false,"accessorySummary":{"title":"{headline}","subtitle":"{tasksRemainingLabel}","sfSymbol":"flag.fill"},"rootNode":{"type":"vStack","spacing":8,"alignment":"leading","children":[{"type":"hStack","spacing":8,"children":[{"type":"text","content":"Thu, Jan 14","style":"kicker","bindKey":"dateLabel"},{"type":"spacer"},{"type":"text","content":"2 tasks left","style":"kicker","bindKey":"tasksRemainingLabel","color":"amber"}]},{"type":"text","content":"Launch in 31 days","style":"headline","maxLines":1,"bindKey":"headline"},{"type":"dotMatrix","totalDots":10,"completedBindKey":"completedCount","totalBindKey":"totalCount","color":"amber"},{"type":"checklist","itemsBindKey":"tasks","checkedColor":"mint"}]}}
    """

    // MARK: Fixture C — Pickleball Scoreboard (#D9F99D Lime)
    public static let pickleballJSON = """
    {"schemaVersion":2,"id":"w-pickleball","title":"Pickleball Scoreboard","kind":"pickleball","surfaceTheme":"lime","typographyScale":"normal","showProgress":true,"refreshPolicy":{"mode":"local","cadence":"manualTap"},"dataSourceBindings":[{"sourceType":"local","readOnly":true}],"allowedDomains":[],"confirmWriteActions":true,"allowRoundedLocation":false,"pauseAfter7DaysInactive":false,"accessorySummary":{"title":"{wins}:{losses}","subtitle":"{winPctLabel}","sfSymbol":"trophy.fill"},"rootNode":{"type":"vStack","spacing":8,"alignment":"leading","children":[{"type":"hStack","spacing":8,"children":[{"type":"text","content":"Pickleball · 67% won","style":"kicker","bindKey":"winPctLabel"},{"type":"spacer"},{"type":"actionButton","label":"Undo","style":"undoPill","action":{"type":"undoCounter","historyKey":"undoStack"}}]},{"type":"scoreGrid","left":{"label":"Wins","bindKey":"wins","color":"green","action":{"type":"incrementCounter","counterKey":"wins","step":1,"maxValue":99,"wrapToZero":false}},"right":{"label":"Losses","bindKey":"losses","color":"coral","action":{"type":"incrementCounter","counterKey":"losses","step":1,"maxValue":99,"wrapToZero":false}}}]}}
    """

    // MARK: Fixture D — Water Tracker (Adaptive)
    public static var waterJSON: String {
        return """
    {"schemaVersion":2,"id":"w-water","title":"Water Tracker","kind":"water","surfaceTheme":"adaptive","accentColor":"cyan","typographyScale":"normal","showProgress":true,"refreshPolicy":{"mode":"local","cadence":"manualTap"},"dataSourceBindings":[{"sourceType":"local","readOnly":true}],"allowedDomains":[],"components":{"goalStatus":{"type":"when","condition":{"op":"numberAtLeast","key":"cups","value":8},"show":{"type":"badge","label":"Goal reached","color":"green"},"otherwise":{"type":"badge","label":"In progress","color":"amber"}}},"confirmWriteActions":true,"allowRoundedLocation":false,"pauseAfter7DaysInactive":false,"accessorySummary":{"title":"{cups}/{goal} cups","subtitle":"{goalSubtitle}","sfSymbol":"drop.fill"},"rootNode":{"type":"vStack","spacing":8,"alignment":"leading","children":[{"type":"hStack","spacing":8,"children":[{"type":"text","content":"Water Tracker","style":"kicker","color":"cyan"},{"type":"spacer"},{"type":"component","name":"goalStatus"}]},{"type":"hStack","spacing":12,"children":[{"type":"progressRing","valueBindKey":"cups","goalBindKey":"goal","unitLabel":"cups","color":"cyan"},{"type":"vStack","spacing":2,"alignment":"leading","children":[{"type":"text","content":"6 of 8 cups","style":"headline","bindKey":"cupsLabel"},{"type":"text","content":"2 cups to goal","style":"body","bindKey":"goalSubtitle","color":"muted"}]},{"type":"spacer"},{"type":"actionButton","label":"+1","style":"primary","color":"blue","action":{"type":"incrementCounter","counterKey":"cups","step":1,"maxValue":12,"wrapToZero":true}}]}]}}
    """
    }

    public static func decode(_ json: String) throws -> WidgetSpec {
        try WidgetSpecMigrator.decode(Data(json.utf8))
    }

    public static var canonical: [WidgetSpec] {
        [meetingJSON, launchJSON, pickleballJSON, waterJSON].compactMap { try? decode($0) }
    }

    public static func canonicalSnapshot(for spec: WidgetSpec) -> WidgetSnapshot {
        switch spec.id {
        case "w-meeting":
            let footer = "Calendar · Live"
            return WidgetSnapshot(widgetId: spec.id,
                strings: ["inMinutes": "In 24m", "meetingTitle": "Budget review", "footerMeta": footer],
                stringArrays: ["bullets": ["Bring Q1 numbers", "Decide team offsite", "Cedar + video"]])
        case "w-launch":
            return WidgetSnapshot(widgetId: spec.id,
                strings: ["dateLabel": "Thu, Jan 14", "headline": "Launch in 31 days", "tasksRemainingLabel": "2 tasks left"],
                numbers: ["completedCount": 1, "totalCount": 3],
                checklists: ["tasks": [ChecklistEntry(label: "QA", done: true), ChecklistEntry(label: "Pricing page", done: false), ChecklistEntry(label: "Press kit", done: false)]])
        case "w-pickleball":
            return WidgetSnapshot(widgetId: spec.id,
                strings: ["winPctLabel": "Pickleball · 67% won"], numbers: ["wins": 4, "losses": 2])
        case "w-water":
            return WidgetSnapshot(widgetId: spec.id,
                strings: ["cupsLabel": "6 of 8 cups", "goalSubtitle": "2 cups to goal"], numbers: ["cups": 6, "goal": 8])
        default:
            return WidgetSnapshot(widgetId: spec.id)
        }
    }

    // MARK: - Gallery

    public struct GalleryTemplate: Identifiable, Sendable {
        public var id: String
        public var title: String
        public var category: String
        public var subtitle: String
        public var sourceLabel: String
        public var costLabel: String
        public var isLocal: Bool
        public var previewKind: WidgetKind
        public var showcaseFamily: WidgetFamilySize
        public var specJSON: String
        public var snapshot: WidgetSnapshot

        public init(
            id: String,
            title: String,
            category: String,
            subtitle: String,
            sourceLabel: String = "Local",
            costLabel: String = "",
            isLocal: Bool = true,
            previewKind: WidgetKind = .custom,
            showcaseFamily: WidgetFamilySize = .medium,
            specJSON: String,
            snapshot: WidgetSnapshot
        ) {
            self.id = id
            self.title = title
            self.category = category
            self.subtitle = subtitle
            self.sourceLabel = sourceLabel
            self.costLabel = costLabel
            self.isLocal = isLocal
            self.previewKind = previewKind
            self.showcaseFamily = showcaseFamily
            self.specJSON = specJSON
            self.snapshot = snapshot
        }

        public func makeSpec(newId: String) throws -> WidgetSpec {
            var spec = try decode(specJSON)
            spec.id = newId
            return spec
        }
    }
}
