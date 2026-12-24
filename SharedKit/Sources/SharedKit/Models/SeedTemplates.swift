import Foundation

// Widget Engine v2 canonical fixtures & bundled 142-template offline catalog.
public enum SeedTemplates {

    public static let meetingJSON = """
    {"format":2,"id":"w-meeting","title":"Meeting Prep","family":"medium","style":{"theme":"cobalt","gradientTo":"plum","gradientDirection":"diagonal","accent":"cyan","font":"humanist"},"state":[{"key":"inMinutes","type":"text","initial":"In 24m","from":{"source":"cal","field":"inMinutes"}},{"key":"meetingTitle","type":"text","initial":"Budget review","from":{"source":"cal","field":"meetingTitle"}},{"key":"bullets","type":"list","initial":["Bring Q1 numbers","Decide team offsite","Cedar + video"],"from":{"source":"cal","field":"bullets"}},{"key":"footerMeta","type":"text","initial":"Calendar · Live"}],"sources":[{"id":"cal","kind":"calendar","refresh":"15min"}],"layout":{"shell":"stack","slots":{"primary":{"type":"vStack","spacing":6,"align":"leading","children":[{"type":"hStack","spacing":8,"children":[{"type":"text","content":"{inMinutes}","style":"kicker","color":"cyan"},{"type":"spacer"},{"type":"actionButton","label":"Join","tone":"whitePill","action":{"type":"openURL","url":"https://meet.google.com/cedar-room"}}]},{"type":"text","content":"{meetingTitle}","style":"headline","maxLines":1},{"type":"bulletList","items":"bullets"},{"type":"text","content":"{footerMeta}","style":"caption","color":"muted","showIn":["large"]}]}}},"accessory":{"title":"{inMinutes}","subtitle":"{meetingTitle}","icon":"calendar"}}
    """

    public static let launchJSON = """
    {"format":2,"id":"w-launch","title":"Launch Countdown","family":"medium","style":{"theme":"berry","gradientTo":"plum","gradientDirection":"diagonal","accent":"amber","font":"geometric"},"state":[{"key":"dateLabel","type":"text","initial":"Thu, Jan 14"},{"key":"headline","type":"text","initial":"Launch in 31 days"},{"key":"tasks","type":"checklist","initial":[{"label":"QA","done":true},{"label":"Pricing page","done":false},{"label":"Press kit","done":false}]}],"derived":[{"key":"doneCount","expr":{"op":"countDone","args":[{"ref":"tasks"}]}},{"key":"totalCount","expr":{"op":"length","args":[{"ref":"tasks"}]}},{"key":"leftCount","expr":{"op":"sub","args":[{"ref":"totalCount"},{"ref":"doneCount"}]}},{"key":"tasksLeft","expr":{"op":"if","args":[{"op":"eq","args":[{"ref":"leftCount"},0]},"All done",{"op":"concat","args":[{"ref":"leftCount"}," left"]}]}}],"sources":[],"layout":{"shell":"checklistCard","slots":{"header":{"type":"hStack","spacing":8,"children":[{"type":"text","content":"{dateLabel}","style":"kicker"},{"type":"spacer"},{"type":"text","content":"{tasksLeft}","style":"kicker","color":"amber"}]},"primary":{"type":"checklist","items":"tasks","checkedColor":"mint"},"secondary":{"type":"dotMatrix","dots":10,"value":"doneCount","goal":"totalCount","color":"amber"},"footer":{"type":"text","content":"{headline}","style":"caption","color":"muted"}}},"accessory":{"title":"{headline}","subtitle":"{tasksLeft}","icon":"flag"}}
    """

    public static let pickleballJSON = """
    {"format":2,"id":"w-pickleball","title":"Pickleball Scoreboard","family":"medium","style":{"theme":"lime","font":"rounded"},"state":[{"key":"wins","type":"number","initial":4,"min":0,"max":99},{"key":"losses","type":"number","initial":2,"min":0,"max":99}],"derived":[{"key":"totalGames","expr":{"op":"add","args":[{"ref":"wins"},{"ref":"losses"}]}},{"key":"winPct","expr":{"op":"if","args":[{"op":"gte","args":[{"ref":"totalGames"},1]},{"op":"round","args":[{"op":"mul","args":[{"op":"div","args":[{"ref":"wins"},{"ref":"totalGames"}]},100]}]},0]}}],"sources":[],"layout":{"shell":"stack","slots":{"primary":{"type":"vStack","spacing":8,"align":"leading","children":[{"type":"hStack","spacing":8,"children":[{"type":"text","content":"Pickleball · {winPct}% won","style":"kicker"},{"type":"spacer"},{"type":"actionButton","label":"Undo","tone":"undoPill","action":{"type":"undo"}}]},{"type":"scoreGrid","left":{"label":"Wins","value":"wins","color":"green","action":{"type":"increment","key":"wins","step":1}},"right":{"label":"Losses","value":"losses","color":"coral","action":{"type":"increment","key":"losses","step":1}}}]}}},"accessory":{"title":"{wins}:{losses}","subtitle":"{winPct}% won","icon":"trophy"}}
    """

    public static let waterJSON = """
    {"format":2,"id":"w-water","title":"Water Tracker","family":"medium","style":{"theme":"adaptive","accent":"cyan","font":"rounded"},"state":[{"key":"cups","type":"number","initial":6,"min":0,"max":12},{"key":"goal","type":"number","initial":8,"min":1,"max":16}],"derived":[{"key":"remaining","expr":{"op":"max","args":[0,{"op":"sub","args":[{"ref":"goal"},{"ref":"cups"}]}]}},{"key":"statusLabel","expr":{"op":"if","args":[{"op":"gte","args":[{"ref":"cups"},{"ref":"goal"}]},"Goal reached","In progress"]}},{"key":"goalSubtitle","expr":{"op":"if","args":[{"op":"gte","args":[{"ref":"cups"},{"ref":"goal"}]},"Daily goal reached!",{"op":"concat","args":[{"ref":"remaining"}," cups to goal"]}]}}],"sources":[],"layout":{"shell":"splitRing","slots":{"header":{"type":"hStack","spacing":8,"children":[{"type":"icon","name":"drop","color":"cyan","chip":true},{"type":"text","content":"WATER","style":"kicker","color":"cyan"},{"type":"spacer"},{"type":"badge","label":"{statusLabel}","color":"cyan"}]},"primary":{"type":"vStack","spacing":2,"align":"leading","children":[{"type":"text","content":"{cups} of {goal}","style":"metric"},{"type":"text","content":"{goalSubtitle}","style":"caption","color":"muted"}]},"secondary":{"type":"progressRing","value":"cups","goal":"goal","unit":"cups","color":"cyan"},"actions":{"type":"actionButton","label":"+1 Cup","tone":"primary","color":"blue","action":{"type":"increment","key":"cups","step":1,"wrap":true}}}},"accessory":{"title":"{cups}/{goal} cups","subtitle":"{statusLabel}","icon":"drop"}}
    """

    public static func decode(_ json: String) throws -> WidgetSpec {
        try JSONCoders.isoDecoder.decode(WidgetSpec.self, from: Data(json.utf8))
    }

    public static var canonical: [WidgetSpec] {
        [meetingJSON, launchJSON, pickleballJSON, waterJSON].compactMap { try? decode($0) }
    }

    public static func canonicalState(for spec: WidgetSpec) -> WidgetState {
        WidgetRuntime.initialState(for: spec, widgetId: spec.id)
    }

    // MARK: - Gallery Template Model (v2)

    public struct GalleryTemplate: Identifiable, Sendable {
        public var id: String
        public var title: String
        public var category: String
        public var subtitle: String
        public var family: WidgetFamilySize
        public var spec: WidgetSpec
        public var initialState: WidgetState

        public init(
            id: String,
            title: String,
            category: String,
            subtitle: String,
            family: WidgetFamilySize? = nil,
            spec: WidgetSpec,
            initialState: WidgetState? = nil
        ) {
            self.id = id
            self.title = title
            self.category = category
            self.subtitle = subtitle
            self.family = family ?? spec.family
            self.spec = spec
            var st = (initialState ?? WidgetRuntime.initialState(for: spec, widgetId: id)).reconciled(with: spec)
            st.widgetId = id
            self.initialState = st
        }

        public func makeSpec(newId: String) -> WidgetSpec {
            var copy = spec
            copy.id = newId
            return copy
        }
    }

    private struct BundledSeedEnvelope: Decodable {
        struct Row: Decodable {
            var id: String
            var title: String
            var category: String
            var description: String
            var family: WidgetFamilySize?
            var spec: WidgetSpec
        }
        var format: Int?
        var templates: [Row]
    }

    /// Loads the bundled 142 migrated v2 templates from SharedKit's Resources.
    public static func bundledV2Templates() -> [GalleryTemplate] {
        guard let url = Bundle.module.url(forResource: "templates_v2_seed", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let envelope = try? JSONCoders.isoDecoder.decode(BundledSeedEnvelope.self, from: data) else {
            return []
        }
        return envelope.templates.map { row in
            GalleryTemplate(
                id: row.id,
                title: row.title,
                category: row.category,
                subtitle: row.description,
                family: row.family ?? row.spec.family,
                spec: row.spec
            )
        }
    }
}
