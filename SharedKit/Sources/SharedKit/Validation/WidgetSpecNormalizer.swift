import Foundation

/// Deterministic pre-decode normalizer for LLM-generated WidgetSpec JSON.
/// Runs on BOTH BYOK and Hosted AI responses before strict Codable decoding
/// and `WidgetSpecValidator.validate(_:)`. Fixes common harmless LLM quirks
/// (code fences, missing schemaVersion, field aliases, null children, raw
/// nested computed ops without `$bind`/`$expr`, low-contrast theme/accent
/// pairs, bogus `eventKit` bindings, and `openURL` host sync) without ever
/// weakening security constraints.
public enum WidgetSpecNormalizer {
    private static let validThemes: Set<String> = [
        "adaptive", "obsidian", "slate", "cream", "cobalt", "berry",
        "lime", "teal", "sky", "amber", "plum", "emerald",
    ]
    private static let validColors: Set<String> = [
        "ink", "muted", "accent", "blue", "indigo", "purple", "pink", "coral",
        "red", "orange", "amber", "yellow", "lime", "green", "mint", "teal", "cyan",
    ]
    private static let validFonts: Set<String> = [
        "system", "rounded", "serif", "monospaced", "avenirNext", "futura",
        "georgia", "helveticaNeue", "americanTypewriter", "menlo", "copperplate", "optima",
    ]
    private static let validBorders: Set<String> = ["none", "thin", "bold", "inset", "glow"]
    private static let validPatterns: Set<String> = ["none", "dots", "grid", "stripes"]
    private static let validGradients: Set<String> = ["vertical", "diagonal", "horizontal", "radial"]
    private static let validFamilies: Set<String> = ["small", "medium", "large"]
    private static let validScales: Set<String> = ["normal", "large"]
    private static let validCadences: Set<String> = ["autoIOS", "hourly", "manualTap", "whenUnlocked"]
    private static let validTextStyles: Set<String> = ["caption", "kicker", "body", "headline", "metric"]
    private static let validButtonTones: Set<String> = ["whitePill", "primary", "subtle", "undoPill"]
    private static let validComputedOps: Set<String> = [
        "add", "sub", "mul", "div", "min", "max", "round",
        "coalesce", "concat", "if", "length", "countWhere",
    ]
    private static let computedOpAliases: [String: String] = [
        "divide": "div",
        "subtract": "sub",
        "multiply": "mul",
        "plus": "add",
        "minus": "sub",
        "sum": "add",
        "avg": "div",
    ]
    private static let numericComputedOps: Set<String> = ["add", "sub", "mul", "div", "min", "max", "round"]

    /// Pairs where the accent color blends into the surface theme, mapped to a crisp high-contrast replacement.
    public static let lowContrastAccentFixes: [String: [String: String]] = [
        "emerald": ["emerald": "mint", "green": "mint", "teal": "mint", "cyan": "ink"],
        "teal": ["teal": "ink", "cyan": "ink", "emerald": "ink"],
        "sky": ["sky": "ink", "blue": "ink", "cyan": "ink"],
        "lime": ["lime": "green", "yellow": "green"],
        "cobalt": ["cobalt": "cyan", "blue": "cyan", "indigo": "cyan"],
        "berry": ["berry": "amber", "red": "amber", "pink": "amber"],
        "amber": ["amber": "ink", "orange": "ink", "yellow": "ink"],
        "plum": ["plum": "pink", "purple": "amber"],
    ]

    private static let calendarKeywords = [
        "calendar", "meeting", "meetings", "event", "events", "schedule",
        "agenda", "reminder", "reminders", "appointment", "standup", "sync",
        "call", "brief", "todo", "to-do",
    ]

    private static let bindKeyRegex = try! NSRegularExpression(pattern: "^[A-Za-z0-9_.-]{1,80}$")

    public static func normalize(raw: String, isEdit: Bool, prompt: String? = nil) -> String {
        let stripped = stripCodeFences(raw)
        guard let extracted = extractFirstJSONObject(stripped),
              let data = extracted.data(using: .utf8),
              var top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return stripped
        }

        if var spec = top["spec"] as? [String: Any] {
            var snap = top["initialSnapshot"] as? [String: Any] ?? [:]
            // Hoist accidental nested spec.initialSnapshot (seen in Cloudflare D1 row #16).
            if let nestedSnap = spec["initialSnapshot"] as? [String: Any] {
                if snap.isEmpty {
                    snap = nestedSnap
                } else {
                    for (bucket, val) in nestedSnap where snap[bucket] == nil {
                        snap[bucket] = val
                    }
                }
                spec.removeValue(forKey: "initialSnapshot")
            }
            let knownKeys = collectSnapshotKeys(from: snap)
            normalizeSpec(&spec, snapshot: &snap, knownKeys: knownKeys, isEdit: isEdit, prompt: prompt)
            top["spec"] = spec
            top["initialSnapshot"] = snap
        } else if var specPatch = top["specPatch"] as? [String: Any] {
            normalizeEnumHygiene(&specPatch, preserveNulls: true)
            if let title = specPatch["title"] as? String {
                let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { specPatch["title"] = String(t.prefix(32)) }
            }
            if let theme = specPatch["surfaceTheme"] as? String,
               let accent = specPatch["accentColor"] as? String,
               let fixed = lowContrastAccentFixes[theme]?[accent] {
                specPatch["accentColor"] = fixed
            }
            top["specPatch"] = specPatch
        }

        guard let outData = try? JSONSerialization.data(withJSONObject: top) else {
            return extracted
        }
        return String(decoding: outData, as: UTF8.self)
    }

    private static func normalizeSpec(
        _ spec: inout [String: Any],
        snapshot: inout [String: Any],
        knownKeys: Set<String>,
        isEdit: Bool,
        prompt: String?
    ) {
        // schemaVersion default to 1 when omitted or string "1"
        if spec["schemaVersion"] == nil {
            spec["schemaVersion"] = 1
        } else if let str = spec["schemaVersion"] as? String, str.trimmingCharacters(in: .whitespaces) == "1" {
            spec["schemaVersion"] = 1
        }

        // Title hygiene (1..32 chars)
        let rawTitle = (spec["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        spec["title"] = String((rawTitle.isEmpty ? "Custom Widget" : rawTitle).prefix(32))

        // Refresh policy cadence aliases
        if var rp = spec["refreshPolicy"] as? [String: Any] {
            let rawCadence = (rp["cadence"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            switch rawCadence {
            case "manual": rp["cadence"] = "manualTap"
            case "auto": rp["cadence"] = "autoIOS"
            case "unlocked": rp["cadence"] = "whenUnlocked"
            default:
                if !validCadences.contains(rawCadence) { rp["cadence"] = "manualTap" }
            }
            rp["mode"] = (rp["mode"] as? String) == "aiSummary" ? "aiSummary" : "local"
            spec["refreshPolicy"] = rp
        } else {
            spec["refreshPolicy"] = ["mode": "local", "cadence": "manualTap"]
        }

        normalizeEnumHygiene(&spec)

        // Low-contrast surfaceTheme + accentColor auto-fix
        if let theme = spec["surfaceTheme"] as? String,
           let accent = spec["accentColor"] as? String,
           let replacement = lowContrastAccentFixes[theme]?[accent] {
            spec["accentColor"] = replacement
        }

        // Layout shell consistency: if slots is non-empty and layout missing/custom with no rootNode, pick a safe shell
        if let slots = spec["slots"] as? [String: Any], !slots.isEmpty {
            let layoutRaw = spec["layout"] as? String
            let hasRoot = spec["rootNode"] is [String: Any]
            if !hasRoot && (layoutRaw == nil || layoutRaw == "custom") {
                if let secondary = slots["secondary"] as? [String: Any],
                   let secType = secondary["type"] as? String,
                   ["progressRing", "gauge", "activityRings"].contains(secType) {
                    spec["layout"] = "splitRing"
                } else {
                    spec["layout"] = "heroMetric"
                }
            }
        }

        // Collect allowedDomains and normalize nodes
        var allowedDomains = Set<String>()
        if let existing = spec["allowedDomains"] as? [Any] {
            for item in existing {
                if let s = item as? String {
                    let clean = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if !clean.isEmpty { allowedDomains.insert(clean) }
                }
            }
        }

        if let root = spec["rootNode"] as? [String: Any] {
            spec["rootNode"] = normalizeNode(root, allowedDomains: &allowedDomains)
        }
        if var slots = spec["slots"] as? [String: Any] {
            var cleanedSlots: [String: Any] = [:]
            for (k, v) in slots {
                if let nodeDict = v as? [String: Any] {
                    cleanedSlots[k] = normalizeNode(nodeDict, allowedDomains: &allowedDomains)
                }
            }
            slots = cleanedSlots
            spec["slots"] = slots
        }
        if let components = spec["components"] as? [String: Any] {
            var cleanedComps: [String: Any] = [:]
            for (k, v) in components {
                if let nodeDict = v as? [String: Any] {
                    cleanedComps[k] = normalizeNode(nodeDict, allowedDomains: &allowedDomains)
                }
            }
            spec["components"] = cleanedComps
        }
        spec["allowedDomains"] = Array(allowedDomains).sorted()

        // Derive numberArrays[key] = [1,0,...] when a heatmap/barChart/sparkline binds to a checklist key
        // (so both countWhere AND the visual chart work seamlessly — observed in 09_coding_heatmap!).
        deriveNumericArraysFromChecklists(spec: spec, snapshot: &snapshot)

        // Deterministically hydrate unresolved {packingDone}/{packingTotal}/{daysLeft} placeholders
        // from checklists & timestamps so users never see raw braces (observed in 06_tokyo_countdown).
        hydrateMissingPlaceholders(spec: &spec, snapshot: &snapshot)

        // Promote cramped countdownHero Medium containing a checklist to Large so pills never clip.
        if (spec["preferredFamily"] as? String) == "medium",
           (spec["layout"] as? String) == "countdownHero",
           specContainsNodeType(spec, target: "checklist") {
            spec["preferredFamily"] = "large"
        }

        // Strip dead undoCounter buttons when no counter controls exist anywhere in the spec.
        let hasCounterControl = specHasCounterControl(spec)
        if !hasCounterControl {
            if let root = spec["rootNode"] as? [String: Any] {
                spec["rootNode"] = stripDeadUndoButtons(root) ?? root
            }
            if var slots = spec["slots"] as? [String: Any] {
                var cleaned: [String: Any] = [:]
                for (k, v) in slots {
                    if let nodeDict = v as? [String: Any], let kept = stripDeadUndoButtons(nodeDict) {
                        cleaned[k] = kept
                    }
                }
                slots = cleaned
                spec["slots"] = slots
            }
        }

        // Normalize spec.computed expressions (wrap raw {"op","args"}, {"var":"k"}, bare string keys in numeric/list ops, flatten deep add chains)
        if let rawComputed = spec["computed"] as? [String: Any] {
            var allKeys = knownKeys
            for k in rawComputed.keys { allKeys.insert(k) }
            var fixedComputed: [String: Any] = [:]
            for (k, v) in rawComputed {
                guard let exprDict = v as? [String: Any],
                      let normExpr = normalizeComputedExpr(exprDict, knownKeys: allKeys) else {
                    continue
                }
                // Drop self-referential computed keys (e.g. tripDate: coalesce($bind:tripDate, ...))
                // so the underlying snapshot value wins instead of triggering a cycle error.
                if computedReferencesKey(normExpr, target: k) {
                    continue
                }
                fixedComputed[k] = normExpr
            }
            if fixedComputed.isEmpty {
                spec.removeValue(forKey: "computed")
            } else {
                spec["computed"] = fixedComputed
            }
        }

        // Normalize accessorySummary safe bounds
        if var acc = spec["accessorySummary"] as? [String: Any] {
            if let title = acc["title"] as? String {
                acc["title"] = String(title.prefix(40))
            }
            if let sym = acc["sfSymbol"] as? String, sym.isEmpty || !isValidSFSymbol(sym) {
                acc.removeValue(forKey: "sfSymbol")
            }
            spec["accessorySummary"] = acc
        }

        // Strip bogus eventKit bindings on non-calendar fresh builds
        if !isEdit, let prompt, !promptIsCalendarRelated(prompt) {
            if let bindings = spec["dataSourceBindings"] as? [[String: Any]] {
                let filtered = bindings.filter { ($0["sourceType"] as? String) != "eventKit" }
                spec["dataSourceBindings"] = filtered.isEmpty
                    ? [["sourceType": "local", "readOnly": true]]
                    : filtered
            }
        }

        // Ensure snapshot buckets are valid dictionaries
        for bucket in ["strings", "numbers", "stringArrays", "numberArrays", "timestamps", "checklists"] {
            if let val = snapshot[bucket], !(val is [String: Any]) {
                snapshot.removeValue(forKey: bucket)
            }
        }
    }

    private static func normalizeEnumHygiene(_ dict: inout [String: Any], preserveNulls: Bool = false) {
        pruneEnum(&dict, key: "surfaceTheme", valid: validThemes, preserveNulls: preserveNulls)
        pruneEnum(&dict, key: "backgroundGradientTo", valid: validThemes, preserveNulls: preserveNulls)
        pruneEnum(&dict, key: "accentColor", valid: validColors, preserveNulls: preserveNulls)
        pruneEnum(&dict, key: "fontDesign", valid: validFonts, preserveNulls: preserveNulls)
        pruneEnum(&dict, key: "borderStyle", valid: validBorders, preserveNulls: preserveNulls)
        pruneEnum(&dict, key: "backgroundPattern", valid: validPatterns, preserveNulls: preserveNulls)
        pruneEnum(&dict, key: "gradientDirection", valid: validGradients, preserveNulls: preserveNulls)
        pruneEnum(&dict, key: "preferredFamily", valid: validFamilies, preserveNulls: preserveNulls)
        pruneEnum(&dict, key: "typographyScale", valid: validScales, preserveNulls: preserveNulls)
    }

    private static func pruneEnum(_ dict: inout [String: Any], key: String, valid: Set<String>, preserveNulls: Bool = false) {
        guard let val = dict[key] else { return }
        if val is NSNull {
            if !preserveNulls { dict.removeValue(forKey: key) }
            return
        }
        if let s = val as? String, !valid.contains(s) {
            dict.removeValue(forKey: key)
        }
    }

    private static func normalizeNode(_ rawNode: [String: Any], allowedDomains: inout Set<String>) -> [String: Any] {
        var n = rawNode

        // Flatten accidental `props` wrapper emitted by some LLMs (without overwriting `type`).
        if let props = n["props"] as? [String: Any] {
            for (k, v) in props where k != "type" && n[k] == nil {
                n[k] = v
            }
            n.removeValue(forKey: "props")
        }

        // Strip null-valued optional fields except booleans/numbers/strings
        for (k, v) in n where v is NSNull {
            n.removeValue(forKey: k)
        }

        let type = (n["type"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        // Common field aliases
        if ["vStack", "hStack", "zStack", "grid"].contains(type) {
            if n["children"] == nil, let items = n["items"] as? [Any] {
                n["children"] = items
                n.removeValue(forKey: "items")
            }
            if let children = n["children"] as? [Any] {
                n["children"] = children.compactMap { item -> [String: Any]? in
                    guard let dict = item as? [String: Any] else { return nil }
                    return normalizeNode(dict, allowedDomains: &allowedDomains)
                }
            }
        }

        if let child = n["child"] as? [String: Any] {
            n["child"] = normalizeNode(child, allowedDomains: &allowedDomains)
        }
        if let show = n["show"] as? [String: Any] {
            n["show"] = normalizeNode(show, allowedDomains: &allowedDomains)
        }
        if let otherwise = n["otherwise"] as? [String: Any] {
            n["otherwise"] = normalizeNode(otherwise, allowedDomains: &allowedDomains)
        }

        switch type {
        case "text":
            if n["style"] == nil, let ts = n["textStyle"] as? String {
                n["style"] = ts
                n.removeValue(forKey: "textStyle")
            }
            if let style = (n["style"] as? String)?.lowercased(), style == "title" || style == "heading" {
                n["style"] = "headline"
            }
            if n["content"] == nil {
                if let t = n["text"] as? String {
                    n["content"] = t
                    n.removeValue(forKey: "text")
                } else if let v = n["value"] as? String {
                    n["content"] = v
                    n.removeValue(forKey: "value")
                }
            }
            pruneEnum(&n, key: "style", valid: validTextStyles)
            pruneEnum(&n, key: "color", valid: validColors)
            if let ml = asInt(n["maxLines"]) {
                n["maxLines"] = max(1, min(6, ml))
            } else {
                n.removeValue(forKey: "maxLines")
            }

        case "icon":
            if n["sfSymbol"] == nil {
                if let s = n["symbol"] as? String { n["sfSymbol"] = s; n.removeValue(forKey: "symbol") }
                else if let s = n["sfSymbolName"] as? String { n["sfSymbol"] = s; n.removeValue(forKey: "sfSymbolName") }
                else if let s = n["name"] as? String { n["sfSymbol"] = s; n.removeValue(forKey: "name") }
            }
            if let sym = n["sfSymbol"] as? String, !isValidSFSymbol(sym) {
                n["sfSymbol"] = "star.fill"
            }
            pruneEnum(&n, key: "color", valid: validColors)
            if let sz = asDouble(n["size"]) {
                n["size"] = max(10, min(64, sz))
            }

        case "badge":
            if n["label"] == nil, let t = n["content"] as? String { n["label"] = t }
            if let lbl = n["label"] as? String {
                let clean = lbl.trimmingCharacters(in: .whitespacesAndNewlines)
                n["label"] = String((clean.isEmpty ? "Info" : clean).prefix(32))
            }
            pruneEnum(&n, key: "color", valid: validColors)

        case "actionButton":
            if n["label"] == nil, let t = n["title"] as? String {
                n["label"] = t
                n.removeValue(forKey: "title")
            }
            if let lbl = n["label"] as? String {
                let clean = lbl.trimmingCharacters(in: .whitespacesAndNewlines)
                n["label"] = String((clean.isEmpty ? "Tap" : clean).prefix(28))
            }
            pruneEnum(&n, key: "style", valid: validButtonTones)
            pruneEnum(&n, key: "color", valid: validColors)
            if let action = n["action"] as? [String: Any] {
                n["action"] = normalizeAction(action, allowedDomains: &allowedDomains)
            }

        case "scoreGrid":
            for side in ["left", "right"] {
                if var tile = n[side] as? [String: Any] {
                    pruneEnum(&tile, key: "color", valid: validColors)
                    if let action = tile["action"] as? [String: Any] {
                        tile["action"] = normalizeAction(action, allowedDomains: &allowedDomains)
                    }
                    n[side] = tile
                }
            }

        case "quickAddRow":
            pruneEnum(&n, key: "color", valid: validColors)
            if let amounts = n["amounts"] as? [Any] {
                var dedup: [Double] = []
                for amt in amounts.compactMap(asDouble) where amt.isFinite && amt != 0 && abs(amt) <= 10_000 {
                    if !dedup.contains(where: { abs($0 - amt) < 1e-9 }) {
                        dedup.append(amt)
                    }
                }
                if dedup.count == 1, let single = dedup.first, let counterKey = n["counterKey"] as? String, !counterKey.isEmpty {
                    // Convert single-element quickAddRow into a crisp primary actionButton
                    // instead of letting WidgetSpecValidator reject amounts.count < 2!
                    let unit = (n["unitLabel"] as? String) ?? ""
                    let prefix = single > 0 ? "+" : ""
                    let numStr = single.rounded() == single ? "\(Int(single))" : String(format: "%.1f", single)
                    let label = String("\(prefix)\(numStr)\(unit)".prefix(28))
                    var action: [String: Any] = [
                        "type": "incrementCounter",
                        "counterKey": counterKey,
                        "step": single,
                        "wrapToZero": false,
                    ]
                    if let maxV = asDouble(n["maxValue"]) { action["maxValue"] = maxV }
                    var btn: [String: Any] = [
                        "type": "actionButton",
                        "label": label,
                        "style": "primary",
                        "action": action,
                    ]
                    if let color = n["color"] as? String { btn["color"] = color }
                    return btn
                } else if dedup.count > 3 {
                    n["amounts"] = Array(dedup.prefix(3))
                } else if !dedup.isEmpty {
                    n["amounts"] = dedup
                }
            }

        case "stepper":
            pruneEnum(&n, key: "color", valid: validColors)
            if let minV = asDouble(n["minValue"]), let maxV = asDouble(n["maxValue"]), maxV <= minV {
                n["maxValue"] = minV + max(1, asDouble(n["step"]) ?? 1)
            }

        case "activityRings":
            if let sz = asDouble(n["size"]) {
                n["size"] = max(36, min(140, sz))
            }

        case "barChart":
            pruneEnum(&n, key: "color", valid: validColors)
            pruneEnum(&n, key: "highlightColor", valid: validColors)
            if let mb = asInt(n["maxBars"]) {
                n["maxBars"] = max(2, min(14, mb))
            }

        case "dotMatrix":
            pruneEnum(&n, key: "color", valid: validColors)
            if let td = asInt(n["totalDots"]) {
                n["totalDots"] = max(1, min(20, td))
            }

        case "progressRing", "progressBar", "sparkline", "gauge", "heatmap", "weekStrip", "miniCalendar", "relativeDate", "checklist":
            pruneEnum(&n, key: "color", valid: validColors)
            pruneEnum(&n, key: "checkedColor", valid: validColors)

        default:
            pruneEnum(&n, key: "color", valid: validColors)
            pruneEnum(&n, key: "surfaceColor", valid: validColors)
        }

        return n
    }

    private static func normalizeAction(_ rawAction: [String: Any], allowedDomains: inout Set<String>) -> [String: Any] {
        var a = rawAction
        for (k, v) in a where v is NSNull { a.removeValue(forKey: k) }
        guard let type = a["type"] as? String else { return a }

        if type == "openURL" {
            if let nested = a["allowedDomains"] as? [Any] {
                for d in nested {
                    if let s = d as? String {
                        let clean = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        if !clean.isEmpty { allowedDomains.insert(clean) }
                    }
                }
                a.removeValue(forKey: "allowedDomains")
            }
            if let arr = a["domainHost"] as? [Any], let first = arr.first as? String {
                a["domainHost"] = first
            }
            let rawUrl = (a["urlTemplate"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let norm = normalizeHttpsURL(rawUrl) {
                a["urlTemplate"] = norm.url
                a["domainHost"] = norm.host
                allowedDomains.insert(norm.host)
            } else if let host = (a["domainHost"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !host.isEmpty {
                a["domainHost"] = host
                a["urlTemplate"] = "https://\(host)"
                allowedDomains.insert(host)
            }
        } else if type == "incrementCounter" {
            if let minV = asDouble(a["minValue"]), let maxV = asDouble(a["maxValue"]), maxV <= minV {
                a["maxValue"] = minV + max(1, asDouble(a["step"]) ?? 1)
            }
        }
        return a
    }

    // MARK: - Computed expression normalization

    private static func normalizeComputedExpr(_ raw: [String: Any], knownKeys: Set<String>, depth: Int = 1) -> [String: Any]? {
        guard depth <= 6,
              let rawOp = raw["op"] as? String,
              let rawArgs = raw["args"] as? [Any] else {
            return nil
        }
        let op = computedOpAliases[rawOp.lowercased()] ?? rawOp
        guard validComputedOps.contains(op) else { return nil }

        // Flatten associative chains like add(add(a,b),c) so depth stays <= 6 and args <= 6
        var flattenedArgs: [Any] = rawArgs
        if op == "add" || op == "mul" {
            var expanded: [Any] = []
            for item in rawArgs {
                if let sub = unwrapExprDict(item),
                   (sub["op"] as? String) == op,
                   let subArgs = sub["args"] as? [Any],
                   expanded.count + subArgs.count <= 6 {
                    expanded.append(contentsOf: subArgs)
                } else {
                    expanded.append(item)
                }
            }
            flattenedArgs = expanded
        }

        var normalizedArgs: [Any] = []
        for (idx, arg) in flattenedArgs.prefix(6).enumerated() {
            if let norm = normalizeComputedValue(arg, op: op, argIndex: idx, knownKeys: knownKeys, depth: depth + 1) {
                normalizedArgs.append(norm)
            }
        }
        if normalizedArgs.isEmpty && op != "coalesce" { return nil }
        return ["op": op, "args": normalizedArgs]
    }

    private static func computedReferencesKey(_ expr: [String: Any], target: String) -> Bool {
        guard let args = expr["args"] as? [Any] else { return false }
        for arg in args {
            guard let dict = arg as? [String: Any] else { continue }
            if (dict["$bind"] as? String) == target { return true }
            if let inner = dict["$expr"] as? [String: Any], computedReferencesKey(inner, target: target) { return true }
        }
        return false
    }

    private static func unwrapExprDict(_ value: Any) -> [String: Any]? {
        guard let d = value as? [String: Any] else { return nil }
        if let inner = d["$expr"] as? [String: Any] { return inner }
        if d["op"] is String && d["args"] is [Any] { return d }
        return nil
    }

    private static func normalizeComputedValue(_ value: Any, op: String, argIndex: Int, knownKeys: Set<String>, depth: Int) -> Any? {
        if value is NSNull { return NSNull() }
        // IMPORTANT: Check NSNumber + CFBooleanGetTypeID BEFORE `as? Bool`!
        // On Apple platforms, `NSNumber(value: 0) as? Bool` bridges to `false` and `1` bridges to `true`.
        if let num = value as? NSNumber {
            if CFGetTypeID(num) == CFBooleanGetTypeID() { return num.boolValue }
            return num.doubleValue.isFinite ? num : 0
        }
        if let b = value as? Bool { return b }
        if let str = value as? String {
            // In length/countWhere first arg, bare string is always a bind key
            if (op == "length" || op == "countWhere") && argIndex == 0 && isBindKey(str) {
                return ["$bind": str]
            }
            // In countWhere second arg, coerce "done"/"true" -> true, "todo"/"undone"/"incomplete"/"false" -> false
            if op == "countWhere" && argIndex == 1 {
                let low = str.lowercased()
                if low == "done" || low == "completed" || low == "true" { return true }
                if low == "todo" || low == "undone" || low == "incomplete" || low == "remaining" || low == "false" { return false }
            }
            // In numeric ops, or when the string exactly matches a known snapshot/computed key, wrap in {"$bind": str}
            if isBindKey(str) && (numericComputedOps.contains(op) || (op == "if" && argIndex == 0) || knownKeys.contains(str)) {
                return ["$bind": str]
            }
            return String(str.prefix(64))
        }
        if let dict = value as? [String: Any] {
            if let b = dict["$bind"] as? String, isBindKey(b) {
                return ["$bind": b]
            }
            if let v = dict["var"] as? String, isBindKey(v) {
                return ["$bind": v]
            }
            if let key = dict["bind"] as? String, isBindKey(key) {
                return ["$bind": key]
            }
            if let inner = dict["$expr"] as? [String: Any] {
                guard let norm = normalizeComputedExpr(inner, knownKeys: knownKeys, depth: depth) else { return nil }
                return ["$expr": norm]
            }
            if dict["op"] is String && dict["args"] is [Any] {
                guard let norm = normalizeComputedExpr(dict, knownKeys: knownKeys, depth: depth) else { return nil }
                return ["$expr": norm]
            }
        }
        return nil
    }

    // MARK: - Helpers

    private static func hydrateMissingPlaceholders(spec: inout [String: Any], snapshot: inout [String: Any]) {
        var tokens = Set<String>()
        let regex = try? NSRegularExpression(pattern: #"\{([A-Za-z][A-Za-z0-9_]{0,31})\}"#)
        func scan(_ text: String) {
            guard let regex else { return }
            let range = NSRange(location: 0, length: text.utf16.count)
            for m in regex.matches(in: text, range: range) {
                if let r = Range(m.range(at: 1), in: text) {
                    tokens.insert(String(text[r]))
                }
            }
        }
        func walk(_ node: [String: Any]) {
            for k in ["content", "label"] {
                if let s = node[k] as? String { scan(s) }
            }
            if let children = node["children"] as? [[String: Any]] { children.forEach(walk) }
            for sub in ["child", "show", "otherwise"] {
                if let d = node[sub] as? [String: Any] { walk(d) }
            }
        }
        if let root = spec["rootNode"] as? [String: Any] { walk(root) }
        if let slots = spec["slots"] as? [String: Any] {
            for v in slots.values { if let d = v as? [String: Any] { walk(d) } }
        }
        guard !tokens.isEmpty else { return }

        let nums = snapshot["numbers"] as? [String: Any] ?? [:]
        let strs = snapshot["strings"] as? [String: Any] ?? [:]
        var computed = spec["computed"] as? [String: Any] ?? [:]
        let checklists = snapshot["checklists"] as? [String: Any] ?? [:]
        let timestamps = snapshot["timestamps"] as? [String: Any] ?? [:]
        let builtIns: Set<String> = ["tasksRemaining", "completedCount", "totalCount"]

        var updatedNumbers = nums
        var numbersChanged = false
        var computedChanged = false

        let f1 = ISO8601DateFormatter()
        f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let f2 = ISO8601DateFormatter()
        f2.formatOptions = [.withInternetDateTime]

        for token in tokens.sorted() {
            if nums[token] != nil || strs[token] != nil || computed[token] != nil || builtIns.contains(token) {
                continue
            }
            let lower = token.lowercased()

            // Checklist-derived counts: *Done / *Completed -> countWhere, *Total / *Count -> length
            if !checklists.isEmpty {
                let matchedKey = checklists.keys.sorted().first { lower.hasPrefix($0.lowercased()) }
                    ?? checklists.keys.sorted().first
                if let clKey = matchedKey {
                    if lower.hasSuffix("done") || lower.hasSuffix("completed") {
                        computed[token] = ["op": "countWhere", "args": [["$bind": clKey], true]]
                        computedChanged = true
                        continue
                    } else if lower.hasSuffix("total") || lower.hasSuffix("count") {
                        computed[token] = ["op": "length", "args": [["$bind": clKey]]]
                        computedChanged = true
                        continue
                    }
                }
            }

            // Timestamp-derived countdown days: *daysLeft* / *daysUntil*
            if (lower.contains("daysleft") || lower.contains("daysuntil")), !timestamps.isEmpty {
                let matchedDate = timestamps.values.compactMap { v -> Date? in
                    guard let s = v as? String else { return nil }
                    return f1.date(from: s) ?? f2.date(from: s)
                }.first
                if let target = matchedDate {
                    let days = max(0, Int(ceil(target.timeIntervalSinceNow / 86400.0)))
                    updatedNumbers[token] = days
                    numbersChanged = true
                }
            }
        }

        if computedChanged && computed.count <= 12 {
            spec["computed"] = computed
        }
        if numbersChanged {
            snapshot["numbers"] = updatedNumbers
        }
    }

    private static func deriveNumericArraysFromChecklists(spec: [String: Any], snapshot: inout [String: Any]) {
        guard let checklists = snapshot["checklists"] as? [String: Any] else { return }
        var chartKeys = Set<String>()
        func collect(_ node: [String: Any]) {
            let t = node["type"] as? String ?? ""
            if ["heatmap", "barChart", "sparkline"].contains(t), let k = node["valuesBindKey"] as? String, !k.isEmpty {
                chartKeys.insert(k)
            }
            if let children = node["children"] as? [[String: Any]] { children.forEach(collect) }
            for sub in ["child", "show", "otherwise"] {
                if let d = node[sub] as? [String: Any] { collect(d) }
            }
        }
        if let root = spec["rootNode"] as? [String: Any] { collect(root) }
        if let slots = spec["slots"] as? [String: Any] {
            for v in slots.values { if let d = v as? [String: Any] { collect(d) } }
        }
        guard !chartKeys.isEmpty else { return }
        var numArrays = snapshot["numberArrays"] as? [String: Any] ?? [:]
        var changed = false
        for key in chartKeys {
            if let existing = numArrays[key] as? [Any], existing.count >= 2 { continue }
            guard let items = checklists[key] as? [[String: Any]], items.count >= 2 else { continue }
            numArrays[key] = items.map { item -> Int in
                guard let n = item["done"] as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else { return 0 }
                return n.boolValue ? 1 : 0
            }
            changed = true
        }
        if changed { snapshot["numberArrays"] = numArrays }
    }

    private static func specContainsNodeType(_ spec: [String: Any], target: String) -> Bool {
        func has(_ node: [String: Any]) -> Bool {
            if (node["type"] as? String) == target { return true }
            if let children = node["children"] as? [[String: Any]], children.contains(where: has) { return true }
            for k in ["child", "show", "otherwise"] {
                if let sub = node[k] as? [String: Any], has(sub) { return true }
            }
            return false
        }
        if let root = spec["rootNode"] as? [String: Any], has(root) { return true }
        if let slots = spec["slots"] as? [String: Any] {
            for v in slots.values { if let sub = v as? [String: Any], has(sub) { return true } }
        }
        return false
    }

    private static func specHasCounterControl(_ spec: [String: Any]) -> Bool {
        func has(_ node: [String: Any]) -> Bool {
            let t = node["type"] as? String ?? ""
            if t == "quickAddRow" || t == "stepper" || t == "scoreGrid" { return true }
            if t == "actionButton", let act = node["action"] as? [String: Any], (act["type"] as? String) == "incrementCounter" {
                return true
            }
            if let children = node["children"] as? [[String: Any]], children.contains(where: has) { return true }
            for k in ["child", "show", "otherwise"] {
                if let sub = node[k] as? [String: Any], has(sub) { return true }
            }
            return false
        }
        if let root = spec["rootNode"] as? [String: Any], has(root) { return true }
        if let slots = spec["slots"] as? [String: Any] {
            for v in slots.values {
                if let sub = v as? [String: Any], has(sub) { return true }
            }
        }
        if let comps = spec["components"] as? [String: Any] {
            for v in comps.values {
                if let sub = v as? [String: Any], has(sub) { return true }
            }
        }
        return false
    }

    private static func stripDeadUndoButtons(_ node: [String: Any]) -> [String: Any]? {
        let t = node["type"] as? String ?? ""
        if t == "actionButton", let act = node["action"] as? [String: Any], (act["type"] as? String) == "undoCounter" {
            return nil
        }
        var copy = node
        if let children = node["children"] as? [[String: Any]] {
            copy["children"] = children.compactMap(stripDeadUndoButtons)
        }
        if let child = node["child"] as? [String: Any] {
            if let kept = stripDeadUndoButtons(child) { copy["child"] = kept } else { return nil }
        }
        if let show = node["show"] as? [String: Any] {
            if let kept = stripDeadUndoButtons(show) { copy["show"] = kept } else { copy.removeValue(forKey: "show") }
        }
        if let otherwise = node["otherwise"] as? [String: Any] {
            if let kept = stripDeadUndoButtons(otherwise) { copy["otherwise"] = kept } else { copy.removeValue(forKey: "otherwise") }
        }
        return copy
    }

    private static func collectSnapshotKeys(from snapshot: [String: Any]) -> Set<String> {
        var keys = Set<String>()
        for bucket in ["strings", "numbers", "stringArrays", "numberArrays", "timestamps", "checklists"] {
            if let dict = snapshot[bucket] as? [String: Any] {
                keys.formUnion(dict.keys)
            }
        }
        return keys
    }

    private static func promptIsCalendarRelated(_ prompt: String) -> Bool {
        let lower = prompt.lowercased()
        return calendarKeywords.contains { lower.contains($0) }
    }

    private static func normalizeHttpsURL(_ rawUrl: String) -> (url: String, host: String)? {
        var url = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else { return nil }
        if let range = url.range(of: "^[a-zA-Z][a-zA-Z0-9+.-]*://", options: .regularExpression) {
            url.replaceSubrange(range, with: "https://")
        } else {
            url = "https://" + url.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        let safeForParse = url.replacingOccurrences(of: "\\{[^}]+\\}", with: "placeholder", options: .regularExpression)
        guard let comps = URLComponents(string: safeForParse),
              comps.scheme?.lowercased() == "https",
              let host = comps.host?.lowercased(),
              !host.isEmpty, host.contains(".") else {
            return nil
        }
        return (url, host)
    }

    private static func isValidSFSymbol(_ symbol: String) -> Bool {
        guard !symbol.isEmpty, symbol.count <= 64 else { return false }
        return symbol.unicodeScalars.allSatisfy {
            (48...57).contains($0.value) || (65...90).contains($0.value) ||
                (97...122).contains($0.value) || $0 == "." || $0 == "_" || $0 == "-"
        }
    }

    private static func isBindKey(_ s: String) -> Bool {
        guard (1...80).contains(s.count) else { return false }
        let range = NSRange(location: 0, length: s.utf16.count)
        return bindKeyRegex.firstMatch(in: s, range: range) != nil
    }

    private static func asDouble(_ v: Any?) -> Double? {
        guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return n.doubleValue.isFinite ? n.doubleValue : nil
    }

    private static func asInt(_ v: Any?) -> Int? {
        asDouble(v).map { Int($0.rounded()) }
    }

    public static func stripCodeFences(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("```") {
            if let firstNewline = s.firstIndex(of: "\n") {
                s = String(s[s.index(after: firstNewline)...])
            }
            if let endRange = s.range(of: "```", options: .backwards) {
                s = String(s[..<endRange.lowerBound])
            }
            s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return s
    }

    private static func extractFirstJSONObject(_ raw: String) -> String? {
        guard let start = raw.firstIndex(of: "{") else { return nil }
        var depth = 0; var inString = false; var escaped = false
        var idx = start
        while idx < raw.endIndex {
            let ch = raw[idx]
            if escaped { escaped = false; idx = raw.index(after: idx); continue }
            if ch == "\\" && inString { escaped = true; idx = raw.index(after: idx); continue }
            if ch == "\"" { inString.toggle() }
            else if !inString && ch == "{" { depth += 1 }
            else if !inString && ch == "}" {
                depth -= 1
                if depth == 0 { return String(raw[start...idx]) }
            }
            idx = raw.index(after: idx)
        }
        return nil
    }
}
