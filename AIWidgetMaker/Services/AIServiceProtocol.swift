import Foundation
import SharedKit

// LLD §6.1/§6.2 — Unified AI interface + enforced system prompt contract.
public protocol AIServiceProtocol: Sendable {
    func buildOrEditWidget(prompt: String, currentSpec: WidgetSpec?, availableSources: [String]) async throws -> WidgetBuildResult
    func summarizeRefresh(spec: WidgetSpec, rawSourcePayload: String) async throws -> WidgetSnapshot
}

public enum AIServiceError: Error, LocalizedError, Equatable, Sendable {
    case proxyNotConfigured
    case signInRequired
    case insufficientCredits
    case byokKeyMissing(provider: String)
    case invalidKey(provider: String, status: Int)
    case malformedJSON(String)
    case httpStatus(Int, detail: String? = nil)
    case transport(String)
    public var message: String {
        switch self {
        case .proxyNotConfigured: return "Widget AI isn't available right now. You can add your own API key in Settings or start from a template."
        case .signInRequired: return "Sign in with Apple to use Widget AI credits."
        case .insufficientCredits: return "You're out of Widget AI credits. Add more credits or switch to your own API key in Settings."
        case .byokKeyMissing(let p): return "No \(p) API key saved yet. Add one in Settings to continue."
        case .invalidKey(let p, _): return "Your \(p) API key wasn't accepted. Double-check the key and try again."
        case .malformedJSON(_): return "Couldn't generate a clean widget for that request. Try rephrasing or trying again."
        case .httpStatus(let s, let detail):
            if let detail, !detail.isEmpty {
                return "Service error (\(s)): \(detail)"
            }
            return "Service error (\(s))."
        case .transport(let d): return "Connection issue: \(d)"
        }
    }
    public var errorDescription: String? { message }
}

/// Maps underlying errors to short user-facing strings. Never dumps raw
/// NSError descriptions (which include UserInfo dictionaries), HTTP codes,
/// or JSON/decoding internals into UI.
public enum FriendlyError {
    public static func message(for error: Error) -> String {
        if let e = error as? AIServiceError {
            switch e {
            case .httpStatus(let code, _):
                switch code {
                case 429: return "Too many requests right now. Please wait a moment and try again."
                case 401, 403: return "Couldn't verify access. Please check your sign-in or API key in Settings."
                case 500...599: return "The AI service is temporarily unavailable. Please try again in a moment."
                default: return "Something went wrong talking to the AI service. Please try again."
                }
            case .malformedJSON(_):
                return "Couldn't generate a clean widget for that request. Try rephrasing or trying again."
            case .transport(_):
                return "Couldn't connect right now. Check your internet connection and try again."
            default:
                return e.message
            }
        }
        if error is ValidationError {
            return "That widget layout couldn't be built safely. Try simplifying your request."
        }
        if error is DecodingError {
            return "We received an unexpected response. Please try again."
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost:
                return "Can't reach the server right now. Please try again."
            case .timedOut:
                return "Request timed out. Please try again."
            case .notConnectedToInternet:
                return "No internet connection."
            case .secureConnectionFailed:
                return "Couldn't establish a secure connection."
            case .networkConnectionLost:
                return "Connection interrupted. Please try again."
            default:
                return "Network issue. Please check your connection and try again."
            }
        }
        return "Something went wrong. Please try again."
    }
}

public enum AISystemPrompt {
    public static var contract: String { contract(isEdit: false) }

    public static func contract(isEdit: Bool) -> String {
        var sourceTypes = ["local", "eventKit"]
        var sourceRules: [String] = [
            "eventKit keys: eventCount,reminderCount,meetingTitle,inMinutes,meetingTime,meetingLocation,meetingTimestamp,eventTitles[],reminderTitles[],reminders[],headline,kicker,bullets[]"
        ]
        if FeatureFlags.healthKit {
            sourceTypes.append("healthKit")
            sourceRules.append("healthKit keys: steps,activeKcal,stepGoal,stepGoalPct,stepsLabel,kcalLabel,headline,kicker,bullets[] (use cadence:\"whenUnlocked\")")
        }
        if FeatureFlags.locationWeather {
            sourceTypes.append("openMeteo")
            sourceRules.append("openMeteo keys: tempF,tempC,windMph,precipProb,uvIndex,condition,tempLabel,summaryLine,bestHourLabel,hourlyTemps[],hourlyLabels[],headline,kicker")
        }
        if FeatureFlags.remoteDataSourcesAndMCP {
            sourceTypes.append("restToken")
            sourceTypes.append("remoteMCP")
            sourceRules.append("restToken(API): set sourceId+fieldMap JSONPath (e.g. {\"price\":\"$.bitcoin.usd\"})")
            sourceRules.append("restToken(RSS): set sourceId+optional fieldMap (rss.feedTitle,latestTitle,latestDate,latestLink,latestImage,titles,count)")
            sourceRules.append("remoteMCP: set sourceId,mcpToolName,optional mcpArgumentsJSON,fieldMap")
        }

        var nodes: [String] = [
            "vStack(spacing?,alignment?:\"leading\"|\"center\",surfaceColor?,children[])",
            "hStack(spacing?,surfaceColor?,children[])",
            "zStack(alignment?,surfaceColor?,children[])",
            "grid(columns:1..4,spacing?,children[])",
            "familyFilter(families:[\"small\"|\"medium\"|\"large\"],child)",
            "spacer()",
            "divider()",
            "icon(sfSymbol,size?,color?,chip?)",
            "image(urlBindKey?,url?,width?,height?,cornerRadius?,contentMode?:\"fill\"|\"fit\",circular?,fallbackSymbol?)",
            "qrCode(content,bindKey?,size?,color?)",
        ]
        if FeatureFlags.locationWeather {
            nodes.append("mapSnapshot(latBindKey?,lonBindKey?,latitude?,longitude?,label?,width?,height?,cornerRadius?)")
        }
        nodes.append(contentsOf: [
            "component(name)",
            "when(condition:WidgetExpression,show,otherwise?)",
            "text(content,style:\"caption\"|\"kicker\"|\"body\"|\"headline\"|\"metric\",maxLines?,bindKey?,color?)",
            "badge(label,color,bindKey?)",
            "deltaBadge(valueBindKey,suffix?,positiveColor?,negativeColor?)",
            "bulletList(bindKey,fallbackItems?[])",
            "dotMatrix(totalDots:1..20,completedBindKey,totalBindKey,color?)",
            "progressBar(valueBindKey,goalBindKey,label?,color?)",
            "progressRing(valueBindKey,goalBindKey,unitLabel?,color?)",
            "activityRings(rings:[{label,valueBindKey,goalBindKey,color}],size?)",
            "gauge(valueBindKey,minValue?,maxValue?,label?,unitLabel?,style?:\"arc\"|\"linear\",color?)",
            "barChart(valuesBindKey,labelsBindKey?,maxBars?:2..14,color?,highlightColor?,barColors?)",
            "sparkline(valuesBindKey,color?,filled?,height?)",
            "heatmap(valuesBindKey,columns?:3..14,color?,maxIntensity?)",
            "stackedBar(segments:[{label,valueBindKey,color}],height?,showLegend?)",
            "weekStrip(highlightedDaysBindKey?,color?)",
            "miniCalendar(highlightedDaysBindKey?,color?)",
            "relativeDate(timestampBindKey,style?:\"relative\"|\"timer\"|\"offset\",fallbackText?,color?)",
            "scoreGrid(left:{label,bindKey,color?,action},right:{...})",
            "checklist(itemsBindKey,checkedColor?)",
            "actionButton(label,style?:\"whitePill\"|\"primary\"|\"subtle\"|\"undoPill\",color?,action)",
            "toggleButton(label,stateKey,onLabel?,offLabel?,onColor?,offColor?,icon?)",
            "stepper(counterKey,label?,step?,minValue?,maxValue?,unitLabel?,color?)",
            "quickAddRow(counterKey,amounts:[],unitLabel?,maxValue?,color?)",
            "statePicker(stateKey,options:[],color?)",
        ])

        var actions: [String] = [
            "incrementCounter(counterKey,step?,minValue?,maxValue?,wrapToZero?)",
            "undoCounter(historyKey?)",
            "toggleChecklistItem(itemsKey?,itemIndex)",
            "toggleFlag(flagKey)",
            "cycleState(stateKey,options[])",
            "setState(stateKey,value)",
            "openURL(urlTemplate,domainHost)",
        ]
        if FeatureFlags.remoteDataSourcesAndMCP {
            actions.append("confirmableWrite(actionId,mcpToolName,requiresTapAgain?)")
        }

        let outputRules: String
        if isEdit {
            outputRules = """
            Output ONLY raw JSON (no markdown/prose).
            For style, theme, font, title, border, pattern, color, size, or snapshot-value edits that keep the same rootNode layout, return a small merge patch:
            {"specPatch":{...changed WidgetSpec fields...},"snapshotPatch":{...changed snapshot keys...}}
            (Set an optional field to null in specPatch to clear it. Omit snapshotPatch if snapshot values don't change.)
            When changing rootNode layout/nodes, return full: {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}
            """
        } else {
            outputRules = "Output ONLY raw JSON (no markdown/prose): {\"spec\":<WidgetSpec>,\"initialSnapshot\":<WidgetSnapshot>}"
        }

        var parts: [String] = [
            "AIWidgetMaker WidgetKit AST compiler.",
            outputRules,
            """
            WidgetSpec: schemaVersion(1, required), id(keep on edit), title(<=32c), kind(meeting|launch|pickleball|water|github|custom), surfaceTheme(adaptive|obsidian|slate|cream|cobalt|berry|lime|teal|sky|amber|plum|emerald), backgroundGradientTo?(theme), accentColor?(ColorToken), typographyScale?(normal|large), fontDesign?(system|rounded|serif|monospaced|avenirNext|futura|georgia|helveticaNeue|americanTypewriter|menlo|copperplate|optima), customBgHex?(#RRGGBB), customBgEndHex?(#RRGGBB), customInkHex?(#RRGGBB), gradientDirection?(vertical|diagonal|horizontal|radial), borderStyle?(none|thin|bold|inset|glow), backgroundPattern?(none|dots|grid|stripes), preferredFamily?(small|medium|large), showProgress?(bool), refreshPolicy?({mode:"local"|"aiSummary",cadence:"autoIOS"|"hourly"|"manualTap"|"whenUnlocked"}), dataSourceBindings?([{sourceType:\(sourceTypes.joined(separator: "|")),sourceId?,fieldMap?,readOnly?}]), allowedDomains?([host] for openURL), accessorySummary?({title,titleBindKey?,subtitle?,subtitleBindKey?,sfSymbol?}), computed?({key:{op,args}}, max12: add|sub|mul|div|min|max|round|coalesce|concat|if|length|countWhere), layout?(heroMetric|splitRing|chartCard|checklistCard|countdownHero|custom), slots?({header?,primary?,secondary?,actions?,footer?}), components?({name:WidgetNode}, max16), rootNode?(depth<=6,nodes<=40 after component expansion).
            Prefer layout+slots (omit rootNode) for balanced S/M/L reflow; use rootNode for bespoke multi-panel boards. Use computed for live derived values (e.g. remaining=max(0,goal-ml)).
            ColorToken: ink|muted|accent|blue|indigo|purple|pink|coral|red|orange|amber|yellow|lime|green|mint|teal|cyan.
            Composition: component(name) reuses spec.components trees; missing names and cycles are invalid. when(condition,show,otherwise?) uses only exists, stringEquals, numberAtLeast, numberAtMost, allOf, anyOf, and not expression ops. Conditions read WidgetSnapshot and do not execute code.
            Nodes (JSON {"type":"<name>",...}, ?=optional): \(nodes.joined(separator: "; ")).
            Actions (JSON {"type":"<name>",...}): \(actions.joined(separator: "; ")).
            WidgetSnapshot: {strings:{},numbers:{},stringArrays:{},numberArrays:{},timestamps:{ISO8601},checklists:{key:[{label,done}]}}. Populate all used bindKeys.
            Size budget: small(170x170,<=3 rows), medium(360x170,<=4 rows), large(360x360,<=6 rows,fit inside 330pt height).
            """,
        ]

        if !sourceRules.isEmpty {
            parts.append("Live sources (bind exact sourceId from request): " + sourceRules.joined(separator: "; ") + ".")
        }

        if !isEdit {
            parts.append("""
            Example:
            {"spec":{"schemaVersion":1,"id":"w-custom-read","title":"Reading Goal","surfaceTheme":"obsidian","accentColor":"purple","accessorySummary":{"title":"{pages}/{goal} pages","sfSymbol":"book.fill"},"rootNode":{"type":"vStack","spacing":8,"alignment":"leading","children":[{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"book.fill","size":13,"color":"purple","chip":true},{"type":"text","content":"READING","style":"kicker","color":"purple"},{"type":"spacer"},{"type":"actionButton","label":"+10p","style":"primary","color":"cyan","action":{"type":"incrementCounter","counterKey":"pages","step":10,"maxValue":500}}]},{"type":"text","content":"{pages} of {goal} pages","style":"headline","maxLines":1},{"type":"progressBar","valueBindKey":"pages","goalBindKey":"goal","label":"Monthly target","color":"mint"}]}},"initialSnapshot":{"numbers":{"pages":120,"goal":300}}}
            """)
        }

        return parts.joined(separator: "\n")
    }

    public static let repairContract = """
    Fix invalid WidgetSpec JSON. Output raw JSON only: {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>} (edits: {"specPatch":{...},"snapshotPatch":{...}}).
    schemaVersion: 1; keep valid components/when.
    surfaceTheme: adaptive|obsidian|slate|cream|cobalt|berry|lime|teal|sky|amber|plum|emerald.
    ColorToken: ink|muted|accent|blue|indigo|purple|pink|coral|red|orange|amber|yellow|lime|green|mint|teal|cyan.
    fontDesign: system|rounded|serif|monospaced|avenirNext|futura|georgia|helveticaNeue|americanTypewriter|menlo|copperplate|optima.
    borderStyle: none|thin|bold|inset|glow. backgroundPattern: none|dots|grid|stripes. gradientDirection: vertical|diagonal|horizontal|radial.
    """

    /// Strips nil/null values and optional fields with decode defaults. schemaVersion remains required.
    /// so `currentSpec` uses far fewer input tokens while remaining 100% lossless on round-trip.
    public static func compactSpecJSON(_ spec: WidgetSpec) -> String {
        guard let rawData = try? JSONEncoder().encode(spec) else { return "{}" }
        guard let rawDict = (try? JSONSerialization.jsonObject(with: rawData)) as? [String: Any] else {
            return String(decoding: rawData, as: UTF8.self)
        }
        var dict = pruneJSONObject(rawDict) as? [String: Any] ?? rawDict

        // Strip top-level keys matching WidgetSpec.init(from:) defaults.
        if (dict["typographyScale"] as? String) == "normal" { dict.removeValue(forKey: "typographyScale") }
        if isJSONBool(dict["showProgress"], equalTo: true) { dict.removeValue(forKey: "showProgress") }
        if isJSONBool(dict["confirmWriteActions"], equalTo: true) { dict.removeValue(forKey: "confirmWriteActions") }
        if isJSONBool(dict["allowRoundedLocation"], equalTo: false) { dict.removeValue(forKey: "allowRoundedLocation") }
        if isJSONBool(dict["pauseAfter7DaysInactive"], equalTo: false) { dict.removeValue(forKey: "pauseAfter7DaysInactive") }
        if let domains = dict["allowedDomains"] as? [Any], domains.isEmpty {
            dict.removeValue(forKey: "allowedDomains")
        }
        if let policy = dict["refreshPolicy"] as? [String: Any],
           (policy["mode"] as? String) == "local",
           (policy["cadence"] as? String) == "manualTap" {
            dict.removeValue(forKey: "refreshPolicy")
        }
        if let bindings = dict["dataSourceBindings"] as? [[String: Any]],
           bindings.count == 1,
           let b = bindings.first,
           (b["sourceType"] as? String) == "local",
           b["sourceId"] == nil,
           b["mcpToolName"] == nil,
           b["mcpArgumentsJSON"] == nil,
           b["fieldMap"] == nil,
           isJSONBool(b["readOnly"], equalTo: true) {
            dict.removeValue(forKey: "dataSourceBindings")
        }
        if var acc = dict["accessorySummary"] as? [String: Any] {
            if (acc["subtitle"] as? String) == "" { acc.removeValue(forKey: "subtitle") }
            dict["accessorySummary"] = acc
        }

        guard let compacted = try? JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys]) else {
            return String(decoding: rawData, as: UTF8.self)
        }
        return String(decoding: compacted, as: UTF8.self)
    }

    private static func isCFBool(_ number: NSNumber) -> Bool {
        CFGetTypeID(number) == CFBooleanGetTypeID()
    }

    private static func isJSONBool(_ value: Any?, equalTo target: Bool) -> Bool {
        guard let num = value as? NSNumber, isCFBool(num) else { return false }
        return num.boolValue == target
    }

    private static func pruneJSONObject(_ value: Any) -> Any {
        if let arr = value as? [Any] {
            return arr.map(pruneJSONObject)
        }
        guard let dict = value as? [String: Any] else { return value }
        var out: [String: Any] = [:]
        for (k, v) in dict {
            if v is NSNull { continue }
            out[k] = pruneJSONObject(v)
        }
        if let type = out["type"] as? String {
            switch type {
            case "icon":
                if isJSONBool(out["chip"], equalTo: false) { out.removeValue(forKey: "chip") }
            case "incrementCounter":
                if isJSONBool(out["wrapToZero"], equalTo: false) { out.removeValue(forKey: "wrapToZero") }
            case "image":
                if (out["contentMode"] as? String) == "fill" { out.removeValue(forKey: "contentMode") }
                if isJSONBool(out["circular"], equalTo: false) { out.removeValue(forKey: "circular") }
            case "sparkline":
                if isJSONBool(out["filled"], equalTo: true) { out.removeValue(forKey: "filled") }
            case "stackedBar":
                if isJSONBool(out["showLegend"], equalTo: true) { out.removeValue(forKey: "showLegend") }
            case "bulletList":
                if let items = out["fallbackItems"] as? [Any], items.isEmpty { out.removeValue(forKey: "fallbackItems") }
            default:
                break
            }
        }
        return out
    }

    public static func snapshotContextSummary(spec: WidgetSpec, snapshot: WidgetSnapshot) -> String {
        var parts: [String] = ["Widget: \(spec.title) (kind: \(spec.kind.rawValue))"]
        if !snapshot.strings.isEmpty {
            let strs = snapshot.strings
                .filter { !$0.value.isEmpty && $0.key != "latestImage" }
                .sorted(by: { $0.key < $1.key })
                .prefix(10)
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: "; ")
            if !strs.isEmpty { parts.append("Strings: \(strs)") }
        }
        if !snapshot.numbers.isEmpty {
            let nums = snapshot.numbers
                .sorted(by: { $0.key < $1.key })
                .prefix(12)
                .map { "\($0.key)=\(WidgetSnapshot.formatNumber($0.value))" }
                .joined(separator: ", ")
            if !nums.isEmpty { parts.append("Numbers: \(nums)") }
        }
        if !snapshot.stringArrays.isEmpty {
            let arrs = snapshot.stringArrays
                .sorted(by: { $0.key < $1.key })
                .prefix(4)
                .map { "\($0.key)=[\($0.value.prefix(8).joined(separator: " | "))]" }
                .joined(separator: "; ")
            if !arrs.isEmpty { parts.append("Lists: \(arrs)") }
        }
        if !snapshot.numberArrays.isEmpty {
            let narrs = snapshot.numberArrays
                .sorted(by: { $0.key < $1.key })
                .prefix(3)
                .map { k, v in "\(k)=[\(v.suffix(12).map(WidgetSnapshot.formatNumber).joined(separator: ", "))]" }
                .joined(separator: "; ")
            if !narrs.isEmpty { parts.append("Series: \(narrs)") }
        }
        if !snapshot.checklists.isEmpty {
            let checks = snapshot.checklists
                .sorted(by: { $0.key < $1.key })
                .prefix(3)
                .map { k, items in
                    let rendered = items.prefix(8).map { "[\($0.done ? "x" : " ")] \($0.label)" }.joined(separator: ", ")
                    return "\(k): \(rendered)"
                }
                .joined(separator: "; ")
            if !checks.isEmpty { parts.append("Checklists: \(checks)") }
        }
        let joined = parts.joined(separator: "\n")
        return joined.count > 2200 ? String(joined.prefix(2200)) + "…" : joined
    }
}

/// Extracts the first balanced JSON object from an LLM response and validates it.
/// On failure the caller runs ONE automatic repair retry (LLD §4.2.7).
public enum WidgetJSONParser {
    private static var isoDecoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    public static func parseBuildResult(_ raw: String) throws -> WidgetBuildResult {
        try parseBuildResult(raw, baseSpec: nil)
    }

    public static func parseBuildResult(_ raw: String, baseSpec: WidgetSpec?) throws -> WidgetBuildResult {
        guard let json = extractJSONObject(raw) else { throw AIServiceError.malformedJSON("no JSON object found") }
        let data = Data(json.utf8)
        guard let topObject = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw AIServiceError.malformedJSON("invalid JSON object")
        }

        // Branch 1: Full {"spec": ..., "initialSnapshot": ...} envelope.
        if topObject["spec"] != nil {
            do {
                var normalizedObject = topObject
                if let specObject = topObject["spec"] as? [String: Any] {
                    let specData = try JSONSerialization.data(withJSONObject: specObject)
                    let migratedSpecData = try WidgetSpecMigrator.migrateJSON(specData)
                    normalizedObject["spec"] = try JSONSerialization.jsonObject(with: migratedSpecData)
                }
                let normalizedData = try JSONSerialization.data(withJSONObject: normalizedObject)
                let envelope = try isoDecoder.decode(WidgetBuildResult.self, from: normalizedData)
                let validSpec = try WidgetSpecValidator.validate(envelope.spec)
                var snap = envelope.initialSnapshot
                if snap != nil {
                    snap?.widgetId = validSpec.id
                    SnapshotMutator.refreshDerivedLabels(&snap!)
                }
                return WidgetBuildResult(spec: validSpec, initialSnapshot: snap, isSnapshotPatch: false)
            } catch let e as ValidationError {
                throw AIServiceError.malformedJSON(e.message)
            } catch let e as AIServiceError { throw e }
            catch { throw AIServiceError.malformedJSON(FriendlyError.message(for: error)) }
        }

        // Branch 2: Compact merge patch {"specPatch": {...}, "snapshotPatch": {...}}.
        if topObject.keys.contains("specPatch") || topObject.keys.contains("snapshotPatch") {
            guard let baseSpec else {
                throw AIServiceError.malformedJSON("specPatch/snapshotPatch requires an existing widget; return full {\"spec\":...,\"initialSnapshot\":...}")
            }
            let specPatch = topObject["specPatch"] as? [String: Any]
            let snapshotPatchDict = (topObject["snapshotPatch"] as? [String: Any])
                ?? (topObject["initialSnapshot"] as? [String: Any])
            let hasSpecPatch = (specPatch?.isEmpty == false)
            let hasSnapshotPatch = (snapshotPatchDict?.isEmpty == false)
            guard hasSpecPatch || hasSnapshotPatch else {
                throw AIServiceError.malformedJSON("Patch object is empty")
            }

            do {
                let mergedSpec: WidgetSpec
                if let specPatch, !specPatch.isEmpty {
                    let baseData = try JSONEncoder().encode(baseSpec)
                    guard var baseDict = (try JSONSerialization.jsonObject(with: baseData)) as? [String: Any] else {
                        throw AIServiceError.malformedJSON("failed to serialize base spec")
                    }
                    for (key, val) in specPatch {
                        if key == "id" { continue }
                        if val is NSNull {
                            baseDict.removeValue(forKey: key)
                        } else if key == "accessorySummary",
                                  var existingAcc = baseDict["accessorySummary"] as? [String: Any],
                                  let accPatch = val as? [String: Any] {
                            for (subKey, subVal) in accPatch {
                                if subVal is NSNull {
                                    existingAcc.removeValue(forKey: subKey)
                                } else {
                                    existingAcc[subKey] = subVal
                                }
                            }
                            baseDict[key] = existingAcc
                        } else {
                            baseDict[key] = val
                        }
                    }
                    let mergedData = try JSONSerialization.data(withJSONObject: baseDict)
                    mergedSpec = try WidgetSpecMigrator.decode(mergedData, using: isoDecoder)
                } else {
                    mergedSpec = baseSpec
                }
                let validSpec = try WidgetSpecValidator.validate(mergedSpec)

                var patchSnap: WidgetSnapshot? = nil
                if let snapshotPatchDict, !snapshotPatchDict.isEmpty {
                    let snapData = try JSONSerialization.data(withJSONObject: snapshotPatchDict)
                    var decoded = try isoDecoder.decode(WidgetSnapshot.self, from: snapData)
                    decoded.widgetId = validSpec.id
                    patchSnap = decoded
                }
                return WidgetBuildResult(spec: validSpec, initialSnapshot: patchSnap, isSnapshotPatch: patchSnap != nil)
            } catch let e as ValidationError {
                throw AIServiceError.malformedJSON(e.message)
            } catch let e as AIServiceError { throw e }
            catch { throw AIServiceError.malformedJSON(FriendlyError.message(for: error)) }
        }

        // Branch 3: Missing both "spec" and patch keys.
        throw AIServiceError.malformedJSON("JSON must contain 'spec' or 'specPatch'/'snapshotPatch'")
    }

    public static func parseSnapshotPatch(_ raw: String, widgetId: String) -> WidgetSnapshot {
        struct SnapshotPatch: Decodable {
            var strings: [String: String]?
            var numbers: [String: Double]?
            var stringArrays: [String: [String]]?
            var numberArrays: [String: [Double]]?
            var timestamps: [String: Date]?
            var checklists: [String: [ChecklistEntry]]?
        }
        var snap = WidgetSnapshot(widgetId: widgetId)
        if let obj = extractJSONObject(raw),
           let data = obj.data(using: .utf8),
           let decoded = try? isoDecoder.decode(SnapshotPatch.self, from: data) {
            snap.strings = decoded.strings ?? [:]
            snap.numbers = decoded.numbers ?? [:]
            snap.stringArrays = decoded.stringArrays ?? [:]
            snap.numberArrays = decoded.numberArrays ?? [:]
            snap.timestamps = decoded.timestamps ?? [:]
            snap.checklists = decoded.checklists ?? [:]
            SnapshotMutator.refreshDerivedLabels(&snap)
        }
        return snap
    }

    public static func extractJSONObject(_ raw: String) -> String? {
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
