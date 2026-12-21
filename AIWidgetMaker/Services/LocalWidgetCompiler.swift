import Foundation
import SharedKit

/// Deterministic on-device compiler used when no hosted proxy / BYOK key is
/// reachable (offline Simulator builds, Airplane Mode). It mirrors the htmlUI
/// studio behaviour: keyword prompts map onto the canonical/tmpl specs, and
/// refinement prompts (larger text, palette, MCP bind, progress) edit the
/// active spec. Real AI paths (HostedCreditsAIClient / DirectBYOKAIClient)
/// are attempted first whenever a key or configured proxy exists.
public enum LocalWidgetCompiler {
    public static func compile(prompt: String, currentSpec: WidgetSpec?) throws -> WidgetBuildResult {
        let lower = prompt.lowercased()
        if var spec = currentSpec {
            if lower.contains("larger") || lower.contains("bigger") { spec.typographyScale = .large }
            if lower.contains("obsidian") { spec.surfaceTheme = .obsidian }
            if lower.contains("slate") { spec.surfaceTheme = .slate }
            if lower.contains("cream") { spec.surfaceTheme = .cream }
            if lower.contains("berry") { spec.surfaceTheme = .berry }
            if lower.contains("deep") && lower.contains("berry") {
                spec.surfaceTheme = .berry
                spec.backgroundGradientTo = .plum
            }
            if lower.contains("lime") { spec.surfaceTheme = .lime }
            if lower.contains("cobalt") || lower.contains("blue") { spec.surfaceTheme = .cobalt }
            if lower.contains("coral") { spec.accentColor = .coral }
            if lower.contains("mint") { spec.accentColor = .mint }
            if lower.contains("amber") { spec.accentColor = .amber }
            if lower.contains("gradient") && spec.backgroundGradientTo == nil { spec.backgroundGradientTo = .plum }
            if lower.contains("progress") { spec.showProgress = true }
            if lower.contains("mcp") && !spec.dataSourceBindings.contains(where: { $0.sourceType == .remoteMCP }) {
                spec.dataSourceBindings.append(WidgetDataBinding(sourceType: .remoteMCP, sourceId: nil, readOnly: true))
            }
            var patchStrings: [String: String] = [:]
            var patchNumbers: [String: Double] = [:]
            var patchArrays: [String: [Double]] = [:]
            if lower.contains("sparkline") || lower.contains("trend chart") || lower.contains("chart") {
                appendNode(.sparkline(valuesBindKey: "trend", color: nil, filled: true, height: 36), to: &spec) { if case .sparkline = $0 { return true }; return false }
                patchArrays["trend"] = [2, 4, 3, 6, 5, 8, 7]
            }
            if lower.contains("quick-add") || lower.contains("quick add") {
                let counterKey = existingCounterKey(in: spec) ?? "quickAddTotal"
                appendNode(.quickAddRow(counterKey: counterKey, amounts: [1, 5], unitLabel: nil, maxValue: nil, color: nil), to: &spec) { if case .quickAddRow = $0 { return true }; return false }
                patchNumbers[counterKey] = 0
            }
            if lower.contains("refresh") {
                appendNode(.refreshButton(label: "Refresh", color: nil), to: &spec) { if case .refreshButton = $0 { return true }; return false }
            }
            if lower.contains("qr") {
                appendNode(.qrCode(content: "https://example.com", bindKey: "qrPayload", size: 88, color: nil), to: &spec) { if case .qrCode = $0 { return true }; return false }
                patchStrings["qrPayload"] = "https://example.com"
            }
            if lower.contains("health") || lower.contains("steps") {
                if !spec.dataSourceBindings.contains(where: { $0.sourceType == .healthKit }) {
                    spec.dataSourceBindings.append(WidgetDataBinding(sourceType: .healthKit, sourceId: "ns-health", readOnly: true))
                }
                appendNode(.progressRing(valueBindKey: "steps", goalBindKey: "stepGoal", unitLabel: "steps", color: nil), to: &spec) { if case .progressRing = $0 { return true }; return false }
                patchNumbers["steps"] = 0
                patchNumbers["stepGoal"] = 10_000
            }
            if lower.contains("reminder") && !spec.dataSourceBindings.contains(where: { $0.sourceType == .eventKit }) {
                spec.dataSourceBindings.append(WidgetDataBinding(sourceType: .eventKit, sourceId: "ns-cal", readOnly: true))
            }
            let patch = (patchStrings.isEmpty && patchNumbers.isEmpty && patchArrays.isEmpty)
                ? nil
                : WidgetSnapshot(widgetId: spec.id, strings: patchStrings, numbers: patchNumbers, numberArrays: patchArrays)
            return WidgetBuildResult(spec: try WidgetSpecValidator.validate(spec), initialSnapshot: patch)
        }

        let canonical = SeedTemplates.canonical
        func pick(_ id: String, title: String? = nil) throws -> WidgetBuildResult {
            guard let seed = canonical.first(where: { $0.id == id }) else { throw AIServiceError.malformedJSON("missing seed \(id)") }
            var s = seed
            let newId = "w-custom-" + UUID().uuidString.prefix(8)
            s.id = newId
            if let title { s.title = title }
            if lower.contains("larger") || lower.contains("bigger") { s.typographyScale = .large }
            if lower.contains("berry") { s.surfaceTheme = .berry }
            let valid = try WidgetSpecValidator.validate(s)
            // Snapshot lookup must use the ORIGINAL seed spec (canonicalSnapshot
            // switches on spec.id); looking up by the renamed id yielded an
            // empty snapshot (0/1 ring, missing checklist, 0 tasks left).
            var snap = SeedTemplates.canonicalSnapshot(for: seed)
            snap.widgetId = valid.id
            return WidgetBuildResult(spec: valid, initialSnapshot: snap)
        }

        if lower.contains("water") || lower.contains("hydration") || lower.contains("cups") {
            return try pick("w-water", title: "Hydration Tracker")
        }
        if lower.contains("launch") || lower.contains("countdown") {
            return try pick("w-launch", title: "Launch Countdown")
        }
        if lower.contains("pickleball") || lower.contains("scoreboard") || lower.contains("wins") {
            return try pick("w-pickleball", title: "Pickleball Scoreboard")
        }
        if lower.contains("meeting") || lower.contains("calendar") || lower.contains("morning") {
            return try pick("w-meeting", title: "Morning Meeting Brief")
        }
        if let tpl = matchedGalleryTemplate(for: lower) {
            let newId = "w-custom-" + UUID().uuidString.prefix(8)
            let spec = try WidgetSpecValidator.validate(try tpl.makeSpec(newId: newId))
            var snap = tpl.snapshot
            snap.widgetId = newId
            return WidgetBuildResult(spec: spec, initialSnapshot: snap)
        }

        // Generic custom widget from the prompt headline.
        let id = "w-custom-" + UUID().uuidString.prefix(8)
        let headline = String(prompt.prefix(38))
        var spec = WidgetSpec(
            id: id,
            title: String(prompt.prefix(26)),
            kind: .custom,
            surfaceTheme: lower.contains("berry") ? .berry : (lower.contains("lime") ? .lime : (lower.contains("cream") ? .cream : .obsidian)),
            refreshPolicy: WidgetRefreshPolicy(mode: .aiSummary, cadence: .autoIOS),
            dataSourceBindings: lower.contains("mcp") ? [WidgetDataBinding(sourceType: .remoteMCP, sourceId: nil)] : [WidgetDataBinding(sourceType: .local)],
            allowedDomains: [],
            pauseAfter7DaysInactive: true,
            accentColor: .cyan,
            rootNode: .vStack(spacing: 8, alignment: "leading", surfaceColor: nil, children: [
                .text(content: "Studio Custom Build", style: .kicker, maxLines: nil, bindKey: "kicker", color: .cyan),
                .text(content: headline, style: .headline, maxLines: 2, bindKey: "headline", color: nil),
                .bulletList(bindKey: "bullets", fallbackItems: ["Live preview ready", "Customize colors & fonts", "Add to your Home Screen"]),
            ])
        )
        if lower.contains("larger") { spec.typographyScale = .large }
        let valid = try WidgetSpecValidator.validate(spec)
        let snap = WidgetSnapshot(
            widgetId: valid.id,
            strings: [
                "kicker": lower.contains("mcp") ? "Remote MCP · 4 tools" : "Studio Custom Build",
                "headline": headline,
            ],
            stringArrays: ["bullets": ["Live preview ready", "Customize colors & fonts", "Add to your Home Screen"]]
        )
        return WidgetBuildResult(spec: valid, initialSnapshot: snap)
    }

    public static func defaultSnapshot(for spec: WidgetSpec, prompt: String) -> WidgetSnapshot {
        if let seed = SeedTemplates.canonical.first(where: { $0.kind == spec.kind }),
           ["w-meeting", "w-launch", "w-pickleball", "w-water"].contains(seed.id) {
            var snap = SeedTemplates.canonicalSnapshot(for: seed)
            snap.widgetId = spec.id
            return snap
        }
        if let tpl = (TemplateCatalogService.loadCached() ?? []).first(where: { (try? $0.makeSpec(newId: "probe"))?.title == spec.title }) {
            var snap = tpl.snapshot; snap.widgetId = spec.id; return snap
        }
        var snap = WidgetSnapshot(widgetId: spec.id)
        snap.strings["kicker"] = prompt.lowercased().contains("mcp") ? "Remote MCP · 4 tools" : "Studio Custom Build"
        snap.strings["headline"] = String(prompt.prefix(38))
        snap.stringArrays["bullets"] = ["Live preview ready", "Customize colors & fonts", "Add to your Home Screen"]
        return snap
    }

    public static func localAnswer(question: String, spec: WidgetSpec, snapshot: WidgetSnapshot) -> String {
        let lower = question.lowercased()
        if lower.contains("risk") {
            let bullets = snapshot.stringArrays["bullets"] ?? []
            return "AI Recommendation:\n1. Review: " + (bullets.first ?? snapshot.strings["headline"] ?? spec.title) + "\n2. Confirm owners and deadlines before the next update.\n3. Flag blockers early in Studio."
        }
        if lower.contains("slack") || lower.contains("update") || lower.contains("draft") {
            return "Draft update: \(spec.title) — \(snapshot.strings["headline"] ?? spec.title). Status on track; next check-in scheduled."
        }
        if lower.contains("question") || lower.contains("prep") {
            return "AI Recommendation:\n1. What are the success criteria?\n2. Who owns the next step?\n3. What could slip, and how do we de-risk it?"
        }
        if lower.contains("summar") {
            let parts = [snapshot.strings["kicker"], snapshot.strings["headline"], (snapshot.stringArrays["bullets"] ?? []).joined(separator: " · ")].compactMap { $0 }.filter { !$0.isEmpty }
            return parts.isEmpty ? "\(spec.title): on track." : parts.joined(separator: " — ")
        }
        return "Based on \(spec.title): \(snapshot.strings["headline"] ?? snapshot.strings["meetingTitle"] ?? "on track"). Ask me to summarize risks, draft an update, or prep questions."
    }

    /// Appends `node` to the root vStack (wrapping the root if needed) unless a
    /// node matching `exists` is already present anywhere in the tree.
    private static func appendNode(_ node: WidgetNode, to spec: inout WidgetSpec, ifMissing exists: (WidgetNode) -> Bool) {
        func contains(_ nodes: [WidgetNode], componentStack: Set<String> = []) -> Bool {
            for n in nodes {
                if exists(n) { return true }
                switch n {
                case .vStack(_, _, _, let c), .hStack(_, _, let c), .zStack(_, _, let c), .grid(_, _, let c):
                    if contains(c, componentStack: componentStack) { return true }
                case .familyFilter(_, let child):
                    if contains([child], componentStack: componentStack) { return true }
                case .when(_, let show, let otherwise):
                    if contains([show] + (otherwise.map { [$0] } ?? []), componentStack: componentStack) { return true }
                case .component(let name):
                    if !componentStack.contains(name), let component = spec.components[name],
                       contains([component], componentStack: componentStack.union([name])) { return true }
                default:
                    break
                }
            }
            return false
        }
        switch spec.rootNode {
        case .vStack(let spacing, let alignment, let surfaceColor, var children):
            guard !contains(children) else { return }
            children.append(node)
            spec.rootNode = .vStack(spacing: spacing, alignment: alignment, surfaceColor: surfaceColor, children: children)
        default:
            guard !contains([spec.rootNode]) else { return }
            spec.rootNode = .vStack(spacing: 8, alignment: "leading", surfaceColor: nil, children: [spec.rootNode, node])
        }
    }

    /// First counter key already used by the spec (action buttons, score grid,
    /// quick-add rows, progress rings) so quick-add tweaks increment the same
    /// value the widget already displays instead of a disconnected counter.
    private static func existingCounterKey(in spec: WidgetSpec) -> String? {
        func search(_ node: WidgetNode, componentStack: Set<String>) -> String? {
            switch node {
            case .actionButton(_, _, _, let action):
                if case .incrementCounter(let key, _, _, _, _) = action { return key }
                return nil
            case .quickAddRow(let key, _, _, _, _):
                return key
            case .progressRing(let valueKey, _, _, _):
                return valueKey
            case .vStack(_, _, _, let c), .hStack(_, _, let c), .zStack(_, _, let c), .grid(_, _, let c):
                for child in c { if let found = search(child, componentStack: componentStack) { return found } }
                return nil
            case .familyFilter(_, let child):
                return search(child, componentStack: componentStack)
            case .when(_, let show, let otherwise):
                if let found = search(show, componentStack: componentStack) { return found }
                return otherwise.flatMap { search($0, componentStack: componentStack) }
            case .component(let name):
                guard !componentStack.contains(name), let component = spec.components[name] else { return nil }
                return search(component, componentStack: componentStack.union([name]))
            case .scoreGrid(let left, let right):
                if case .incrementCounter(let key, _, _, _, _) = left.action { return key }
                if case .incrementCounter(let key, _, _, _, _) = right.action { return key }
                return nil
            default:
                return nil
            }
        }
        return search(spec.rootNode, componentStack: [])
    }

    private static func matchedGalleryTemplate(for lower: String) -> SeedTemplates.GalleryTemplate? {
        let map: [([String], String)] = [
            (["wifi", "wi-fi", "qr"], "fun-guest-wifi"),
            (["vibe", "dnd", "do not disturb", "status"], "fun-vibe-switch"),
            (["dinner", "roulette", "tacos", "ramen", "pizza", "sushi"], "fun-dinner-pick"),
            (["hydration", "ml", "quick add", "bottle"], "hab-hydration-bar"),
            (["budget", "expense", "spending", "bills", "split"], "fin-budget-split"),
            (["morning", "routine", "sunlight", "meds"], "hab-morning-ritual"),
            (["fitness ring", "activity ring", "triple ring", "move goal"], "hab-activity-rings"),
            (["heatmap", "habit", "28-day", "streak grid"], "hab-28day-grid"),
            (["battery", "energy", "gauge"], "hab-body-battery"),
            (["sparkline", "mrr", "crypto", "stock", "revenue", "portfolio"], "pro-mrr-spark"),
            (["calendar", "milestone", "month"], "pro-sprint-cal"),
            (["commute", "map", "location", "pin", "spot"], "fun-commute-spot"),
            (["pet", "dog", "cat", "mochi", "feed"], "fun-pet-fed"),
            (["who owes", "coffee tab"], "fun-coffee-tab"),
            (["friday", "weekend"], "cnt-friday"),
            (["game", "mario", "ping-pong"], "fun-game-night"),
            (["delivery", "takeout", "saving", "save money"], "fin-skip-delivery"),
            (["plant", "monstera", "pothos"], "fun-plant-club"),
            (["trip", "flight", "packing", "vacation"], "cnt-packing"),
            (["book", "reading", "pages"], "hab-reading-pages"),
            (["caffeine", "coffee"], "hab-caffeine"),
            (["push-up", "pushup", "workout", "squat", "steps", "health"], "hab-pushups"),
            (["fasting"], "hab-fasting-timer"),
            (["stretch", "eye break", "posture"], "hab-stretch"),
            (["pomodoro", "sprint"], "pro-pomodoro"),
            (["focus", "bar chart", "weekly"], "pro-focus-week"),
            (["shield", "deep work", "no-meeting"], "pro-deep-work"),
            (["priority", "priorities", "to-do", "todo", "shopping", "checklist"], "pro-top-three"),
        ]
        let cached = TemplateCatalogService.loadCached() ?? []
        for (keywords, id) in map where keywords.contains(where: { lower.contains($0) }) {
            if let tpl = cached.first(where: { $0.id == id }) {
                return tpl
            }
        }
        return nil
    }
}
