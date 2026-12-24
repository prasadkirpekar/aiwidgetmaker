import Foundation

/// Deterministic <1ms quality gate run after validation on AI-generated widgets.
/// Catches layout clipping, missing/blank bindings, unresolved `{placeholders}`,
/// static stale counters, Small overcrowding, Large sparsity, redundant double
/// progress bars, wrong `computed` target types, and visual-craft issues.
public struct WidgetQualityReport: Equatable, Sendable {
    public var critical: [String]
    public var warnings: [String]
    public var score: Int

    public init(critical: [String], warnings: [String], score: Int) {
        self.critical = critical
        self.warnings = warnings
        self.score = score
    }

    public var isClean: Bool { critical.isEmpty }
}

public enum WidgetQualityAuditor {
    private static let richLargeNodes: Set<String> = [
        "barChart", "sparkline", "heatmap", "checklist", "miniCalendar",
        "weekStrip", "bulletList", "dotMatrix", "stackedBar", "mapSnapshot", "image",
    ]
    private static let instructionRegex = try! NSRegularExpression(
        pattern: #"\b(tap (a|an|the|to|any)|press (to|the)|whenever you|starts at zero|track (today'?s|your)|click (here|to)|use this widget)\b"#,
        options: .caseInsensitive
    )
    private static let staleDerivedRegex = try! NSRegularExpression(
        pattern: #"(\d+%|\b(left|remaining|to go)\b)"#,
        options: .caseInsensitive
    )
    private static let zeroPromptKeywords = ["zero", "empty", "0/", "start at 0", "starts at 0", "from 0"]

    private static let lowContrastPairs: [WidgetSurfaceTheme: Set<ColorToken>] = [
        .emerald: [.green, .teal, .cyan],
        .teal: [.cyan],
        .sky: [.blue, .cyan],
        .lime: [.yellow, .lime],
        .cobalt: [.blue, .indigo],
        .berry: [.pink, .red],
        .amber: [.orange, .yellow, .amber],
    ]

    public static func audit(
        spec: WidgetSpec,
        snapshot: WidgetSnapshot?,
        prompt: String? = nil
    ) -> WidgetQualityReport {
        var critical: [String] = []
        var warnings: [String] = []

        let family = spec.preferredFamily ?? .medium
        let baseSnap = snapshot ?? WidgetSnapshot(widgetId: spec.id)
        let resolved = spec.resolvedSnapshot(from: baseSnap)
        let allowZero = (prompt ?? "").lowercased().contains(whereAny: zeroPromptKeywords)

        // 1. Height budget check (true iPhone WidgetKit reference bounds)
        let estH = WidgetHeightBudget.estimatedContentHeight(of: spec, family: family)
        let maxH = WidgetHeightBudget.maxContentHeight(for: family)
        if estH - maxH > 4.0 {
            critical.append(
                "Content height ~\(Int(estH.rounded()))pt exceeds \(family.rawValue) budget (\(Int(maxH.rounded()))pt). " +
                "Use layout:\"splitRing\" or combine metric + ring/chart horizontally in an hStack, shrink rings to <=72pt, or remove a row."
            )
        }

        // 2. Gather rendered root nodes
        let renderedRoots: [WidgetNode]
        if let layout = spec.layout, layout != .custom, let slots = spec.slots, !slots.isEmpty {
            renderedRoots = slots.allNodes.map(\.node)
        } else {
            renderedRoots = [spec.rootNode]
        }

        var nodeCount = 0
        var hasRichLarge = false
        var hasCounterControl = false
        var hasUndo = false
        var hasWordy = false
        var zeroSeeded = false
        var quickAddOverflow = false
        var progressValueKeys: [String] = []
        var staticTexts: [String] = []
        var smallIssues = Set<String>()

        func checkPlaceholders(_ text: String, context: String) {
            let after = SnapshotInterpolator.resolve(text, snapshot: resolved)
            if let open = after.firstIndex(of: "{"), after[open...].contains("}") {
                let msg = "Unresolved placeholder in \(context) (\"\(String(after.prefix(40)))\"). Populate matching keys in initialSnapshot or spec.computed."
                if !critical.contains(msg) { critical.append(msg) }
            }
        }

        func walk(_ node: WidgetNode, stack: Set<String> = []) {
            nodeCount += 1
            switch node {
            case .component(let name):
                guard !stack.contains(name), let def = spec.components[name] else { return }
                walk(def, stack: stack.union([name]))
            case .familyFilter(let families, let child):
                guard families.contains(family) else { return }
                walk(child, stack: stack)
            case .when(_, let show, let otherwise):
                walk(show, stack: stack)
                if let otherwise { walk(otherwise, stack: stack) }
            case .vStack(_, _, _, let children), .hStack(_, _, let children), .zStack(_, _, let children), .grid(_, _, let children):
                children.forEach { walk($0, stack: stack) }

            case .text(let content, _, _, let bindKey, _):
                if let bindKey, !bindKey.isEmpty {
                    let hasStr = resolved.strings[bindKey] != nil
                    let hasNum = resolved.numbers[bindKey] != nil
                    if !hasStr && !hasNum && content.isEmpty {
                        critical.append("Text bindKey '\(bindKey)' is missing from initialSnapshot/computed.")
                    }
                } else if !content.isEmpty {
                    checkPlaceholders(content, context: "text")
                    if !content.contains("{") {
                        staticTexts.append(content)
                    }
                    let words = content.split(whereSeparator: \.isWhitespace).count
                    if !hasWordy && (words > 8 || matches(instructionRegex, content)) {
                        hasWordy = true
                        warnings.append("Shorten or remove filler/instructional copy (\"\(String(content.prefix(44)))\").")
                    }
                }

            case .badge(let label, _, let bindKey):
                if let bindKey, !bindKey.isEmpty {
                    if resolved.strings[bindKey] == nil && resolved.numbers[bindKey] == nil && label.isEmpty {
                        critical.append("Badge bindKey '\(bindKey)' is missing from initialSnapshot/computed.")
                    }
                } else {
                    checkPlaceholders(label, context: "badge")
                }

            case .actionButton(let label, _, _, let action):
                checkPlaceholders(label, context: "actionButton")
                if case .undoCounter = action { hasUndo = true }
                if case .incrementCounter = action { hasCounterControl = true }

            case .progressBar(let vKey, let gKey, let label, _):
                if let label { checkPlaceholders(label, context: "progressBar.label") }
                progressValueKeys.append(vKey)
                guard let v = resolved.numbers[vKey], let g = resolved.numbers[gKey], g > 0 else {
                    critical.append("progressBar requires numeric '\(vKey)' and '\(gKey)' (>0) in initialSnapshot/computed.")
                    break
                }
                if v == 0 && !allowZero { zeroSeeded = true }

            case .progressRing(let vKey, let gKey, _, _):
                progressValueKeys.append(vKey)
                guard let v = resolved.numbers[vKey], let g = resolved.numbers[gKey], g > 0 else {
                    critical.append("progressRing requires numeric '\(vKey)' and '\(gKey)' (>0) in initialSnapshot/computed.")
                    break
                }
                if v == 0 && !allowZero { zeroSeeded = true }

            case .activityRings(let rings, let size):
                if family == .medium && (size ?? 74) > 90 {
                    critical.append("activityRings size \(Int(size ?? 74))pt is too tall for medium (132pt usable). Set size <= 76 and place rings beside labels in an hStack.")
                }
                for ring in rings {
                    guard let v = resolved.numbers[ring.valueBindKey], let g = resolved.numbers[ring.goalBindKey], g > 0 else {
                        critical.append("activityRings '\(ring.label)' requires numeric '\(ring.valueBindKey)' and '\(ring.goalBindKey)' (>0).")
                        continue
                    }
                    if v == 0 && !allowZero { zeroSeeded = true }
                }

            case .barChart(let valuesKey, _, let maxBars, _, _, _):
                hasRichLarge = true
                if family == .small && (maxBars ?? 7) > 5 { smallIssues.insert("barChart > 5 bars") }
                let arr = resolved.numberArrays[valuesKey] ?? []
                if arr.count < 2 {
                    critical.append("barChart '\(valuesKey)' must have >= 2 numbers in initialSnapshot.numberArrays.")
                }

            case .sparkline(let valuesKey, _, _, _):
                hasRichLarge = true
                let arr = resolved.numberArrays[valuesKey] ?? []
                if arr.count < 2 {
                    critical.append("sparkline '\(valuesKey)' must have >= 2 numbers in initialSnapshot.numberArrays.")
                }

            case .heatmap(let valuesKey, _, _, _):
                hasRichLarge = true
                let arr = resolved.numberArrays[valuesKey] ?? []
                if arr.count < 2 {
                    critical.append("heatmap '\(valuesKey)' must have >= 2 numbers in initialSnapshot.numberArrays.")
                }

            case .stackedBar(let segments, _, _):
                hasRichLarge = true
                var sum = 0.0
                for seg in segments {
                    guard let v = resolved.numbers[seg.valueBindKey] else {
                        critical.append("stackedBar segment '\(seg.label)' missing numeric '\(seg.valueBindKey)' in initialSnapshot.numbers.")
                        continue
                    }
                    sum += max(0, v)
                }
                if sum <= 0 {
                    critical.append("stackedBar segment values sum to 0; seed realistic positive numbers.")
                }

            case .checklist(let key, _):
                hasRichLarge = true
                if family == .small { smallIssues.insert("checklist") }
                let items = resolved.checklists[key] ?? []
                if items.isEmpty {
                    critical.append("checklist '\(key)' must be seeded with items in initialSnapshot.checklists.")
                } else if !allowZero && items.allSatisfy({ !$0.done }) {
                    warnings.append("Seed checklist '\(key)' with 1-2 items already checked so completion looks alive.")
                }

            case .bulletList:
                hasRichLarge = true
                if family == .small { smallIssues.insert("bulletList") }

            case .dotMatrix:
                hasRichLarge = true

            case .miniCalendar, .weekStrip, .mapSnapshot, .image:
                hasRichLarge = true

            case .relativeDate(let tsKey, _, let fallback, _):
                if resolved.timestamps[tsKey] == nil && (fallback?.isEmpty ?? true) {
                    critical.append("relativeDate '\(tsKey)' missing ISO8601 timestamp in initialSnapshot.timestamps (and no fallbackText).")
                }

            case .scoreGrid(let left, let right):
                hasCounterControl = true
                if resolved.numbers[left.bindKey] == nil || resolved.numbers[right.bindKey] == nil {
                    critical.append("scoreGrid requires numeric '\(left.bindKey)' and '\(right.bindKey)' in initialSnapshot.numbers.")
                }

            case .quickAddRow(_, let amounts, _, _, _):
                hasCounterControl = true
                if family == .small { smallIssues.insert("quickAddRow") }
                if amounts.count > 3 { quickAddOverflow = true }

            case .stepper(_, let label, _, _, _, _, _):
                hasCounterControl = true
                if let label { checkPlaceholders(label, context: "stepper.label") }
                if family == .small && label != nil { smallIssues.insert("labeled stepper") }

            case .gauge(_, _, _, let label, _, _, _):
                if let label { checkPlaceholders(label, context: "gauge.label") }

            default:
                break
            }
        }

        renderedRoots.forEach { walk($0) }

        // 3. Computed sanity check (e.g. countWhere targeting non-checklist array)
        if let computed = spec.computed {
            for (k, expr) in computed {
                if expr.op == .countWhere {
                    if case .bind(let target)? = expr.args.first {
                        if resolved.checklists[target] == nil {
                            critical.append("computed '\(k)' uses countWhere on '\(target)', which is not a checklist in initialSnapshot.checklists.")
                        }
                    } else {
                        critical.append("computed '\(k)' countWhere requires {\"$bind\":\"checklistKey\"} as first arg.")
                    }
                }
            }
        }

        // 4. Static stale derived labels next to interactive counters
        if hasCounterControl {
            for text in staticTexts where matches(staleDerivedRegex, text) {
                critical.append("Static label \"\(String(text.prefix(36)))\" won't update on tap. Use spec.computed + {placeholder} instead.")
                break
            }
        }

        // 5. Family fit & density
        if family == .small && (!smallIssues.isEmpty || nodeCount > 9) {
            let reason = smallIssues.isEmpty ? "\(nodeCount) nodes" : Array(smallIssues).sorted().joined(separator: ", ")
            critical.append("Small widget (158×158) is too dense (\(reason)). Keep <= 3 rows with 1 hero metric/ring, or use preferredFamily:\"medium\".")
        }
        if family == .large && !hasRichLarge {
            critical.append("Large widget (338×345) is sparse: add a rich second band (barChart, sparkline, heatmap, checklist, or calendar) or switch preferredFamily:\"medium\".")
        }

        // 6. Redundant double progress bars/rings tracking the same metric
        if progressValueKeys.count >= 2 {
            var counts: [String: Int] = [:]
            for k in progressValueKeys { counts[k, default: 0] += 1 }
            if let dup = counts.first(where: { $0.value >= 2 })?.key {
                warnings.append("Redundant progress indicators both track '\(dup)'. Use either progressRing OR progressBar, not both.")
            }
        }

        // 7. Soft polish warnings
        if quickAddOverflow {
            warnings.append("quickAddRow has >3 buttons — trim to 2-3 concise amounts.")
        }
        if hasCounterControl && !hasUndo {
            warnings.append("Interactive counter is missing an Undo pill (action.type:\"undoCounter\").")
        }
        if !hasCounterControl && hasUndo {
            warnings.append("Remove unused Undo button (no interactive counter exists in this widget).")
        }
        if zeroSeeded {
            warnings.append("Progress starts at 0% — seed initialSnapshot at ~55-75% progress so preview looks alive.")
        }
        if let accent = spec.accentColor, lowContrastPairs[spec.surfaceTheme]?.contains(accent) == true {
            warnings.append("Low contrast: '\(accent.rawValue)' on '\(spec.surfaceTheme.rawValue)' theme.")
        }

        let score = max(0, min(100, 100 - critical.count * 25 - warnings.count * 5))
        return WidgetQualityReport(critical: critical, warnings: warnings, score: score)
    }

    private static func matches(_ regex: NSRegularExpression, _ text: String) -> Bool {
        let range = NSRange(location: 0, length: text.utf16.count)
        return regex.firstMatch(in: text, range: range) != nil
    }
}

private extension String {
    func contains(whereAny needles: [String]) -> Bool {
        needles.contains { self.contains($0) }
    }
}
