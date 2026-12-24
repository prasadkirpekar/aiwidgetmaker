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
    /// Preserves raw JSON/validation/decoding details for internal AI repair retries
    /// while keeping `message` / `errorDescription` friendly for end-user UI.
    public var diagnosticDescription: String {
        switch self {
        case .malformedJSON(let detail):
            return detail.isEmpty ? "Invalid WidgetSpec JSON" : detail
        case .httpStatus(let code, let detail):
            if let detail, !detail.isEmpty { return "HTTP \(code): \(detail)" }
            return "HTTP \(code)"
        default:
            return message
        }
    }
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
            KEEP the existing preferredFamily unless the user explicitly asks to resize (small/medium/large).
            For style, theme, font, title, border, pattern, color, size, or snapshot-value edits that keep the same rootNode/slots layout, return a small merge patch:
            {"specPatch":{...changed WidgetSpec fields...},"snapshotPatch":{...changed snapshot keys...}}
            (Set an optional field to null in specPatch to clear it. Omit snapshotPatch if snapshot values don't change.)
            When changing layout/slots/rootNode structure, return full: {"designBrief":{"palette":"...","voice":"...","hero":"...","interaction":"..."},"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}
            """
        } else {
            outputRules = """
            Output ONLY raw JSON (no markdown/prose) starting with a concise 4-field art-direction plan before spec:
            {"designBrief":{"palette":"<bespoke dual-tone gradient or editorial theme matching topic>","voice":"<matched fontDesign>","hero":"<1 crisp ink focal metric + 1 visual centerpiece, zero duplicate numbers>","interaction":"<live tap/computed feedback>"},"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}
            """
        }

        var parts: [String] = [
            "You are an Apple Design Award iOS WidgetKit Art Director & AST compiler. Every widget must deliver an instant 'aha!' first-party look.",
            outputRules,
            """
            WidgetSpec: schemaVersion(1, required), id(keep on edit), title(<=32c), kind(meeting|launch|pickleball|water|github|custom), surfaceTheme(adaptive|obsidian|slate|cream|cobalt|berry|lime|teal|sky|amber|plum|emerald), backgroundGradientTo?(theme), accentColor?(ColorToken), typographyScale?(normal|large), fontDesign?(system|rounded|serif|monospaced|avenirNext|futura|georgia|helveticaNeue|americanTypewriter|menlo|copperplate|optima), customBgHex?(#RRGGBB), customBgEndHex?(#RRGGBB), customInkHex?(#RRGGBB), gradientDirection?(vertical|diagonal|horizontal|radial), borderStyle?(none|thin|bold|inset|glow), backgroundPattern?(none|dots|grid|stripes), preferredFamily?(small|medium|large), showProgress?(bool), refreshPolicy?({mode:"local"|"aiSummary",cadence:"autoIOS"|"hourly"|"manualTap"|"whenUnlocked"}), dataSourceBindings?([{sourceType:\(sourceTypes.joined(separator: "|")),sourceId?,fieldMap?,readOnly?}]), allowedDomains?([host] for openURL), accessorySummary?({title,titleBindKey?,subtitle?,subtitleBindKey?,sfSymbol?}), computed?({key:{op,args}}, max12), layout?(heroMetric|splitRing|chartCard|checklistCard|countdownHero|custom), slots?({header?,primary?,secondary?,actions?,footer?}), components?({name:WidgetNode}, max16), rootNode?(depth<=6,nodes<=40 after component expansion).
            STRICT computed syntax (never omit $bind or $expr!):
            - Ops: add|sub|mul|div|min|max|round|coalesce|concat|if|length|countWhere (max 6 args per op, depth <= 6).
            - EVERY operand MUST be a literal (number/string/bool/null), {"$bind":"snapshotOrComputedKey"}, or {"$expr":{"op":"...","args":[...]}}. NEVER write bare {"op":...} inside args or bare key strings!
            - countWhere ONLY works on checklist keys (initialSnapshot.checklists): {"op":"countWhere","args":[{"$bind":"habits"},true]}. NEVER use countWhere on numberArrays or subtract ISO date strings!
            - length works on checklists/stringArrays/numberArrays/strings: {"op":"length","args":[{"$bind":"habits"}]}.
            ColorToken: ink|muted|accent|blue|indigo|purple|pink|coral|red|orange|amber|yellow|lime|green|mint|teal|cyan.
            Composition: component(name) reuses spec.components trees. when(condition,show,otherwise?) uses exists, stringEquals, numberAtLeast, numberAtMost, allOf, anyOf, not.
            Nodes (JSON {"type":"<name>",...}, ?=optional): \(nodes.joined(separator: "; ")).
            Actions (JSON {"type":"<name>",...}): \(actions.joined(separator: "; ")).
            WidgetSnapshot: {strings:{},numbers:{},stringArrays:{},numberArrays:{},timestamps:{ISO8601},checklists:{key:[{label,done}]}}. Populate EVERY bindKey, valuesBindKey, itemsBindKey, timestampBindKey, and {placeholder} used!
            Apple Design Award Art-Direction & Craft Rules:
            1. CURATED ATMOSPHERE & DEPTH (NO LAZY FLAT OBSIDIAN): Pick palettes & fonts tailored to the topic!
               - Editorial / Quotes / Reading / Routines: warm paper cream ("surfaceTheme":"cream", customBgHex:"FBF7EE", customBgEndHex:"F2EAD7", customInkHex:"1C1917", borderStyle:"inset", fontDesign:"georgia" or "optima").
               - Wellness / Hydration / Running: lush dual-tone gradients (surfaceTheme:"emerald", backgroundGradientTo:"teal", accentColor:"mint", fontDesign:"rounded") or deep ocean (customBgHex:"0C4A6E", customBgEndHex:"1E3A8A", customInkHex:"F0F9FF", accentColor:"cyan").
               - Travel / Launches / Events: rich twilight gradient (surfaceTheme:"cobalt" or "berry", backgroundGradientTo:"plum", accentColor:"amber" or "cyan", fontDesign:"futura").
               - Finance / Dev / Telemetry / Coffee Lab: sleek dark slate gradient (customBgHex:"141720", customBgEndHex:"1E2433", customInkHex:"F8FAFC", borderStyle:"thin", fontDesign:"avenirNext" or "menlo").
               - Sports / Scoreboards: vibrant court lime (surfaceTheme:"lime", accentColor:"green", fontDesign:"rounded" or "futura").
               - Use surfaceColor on inner vStack/hStack containers to create subtle frosted bento sub-cards when grouping stats or controls!
            2. CRISP TYPOGRAPHY HIERARCHY & UNITS:
               - OMIT color (or set color:"ink") on primary .metric and .headline text so hero numbers render in crisp white/dark ink! Reserve accentColor and semantic hues (coral, mint, amber, cyan, purple) for icons, kickers, badges, rings, charts, and primary buttons.
               - ALWAYS include units directly in content (e.g. "{totalKm} km", "${spent}", "{mg} mg") and DO NOT set bindKey on text/badge when content/label already uses {placeholder} interpolation!
            3. SINGLE HERO FOCAL POINT (ZERO REDUNDANCY):
               - NEVER display the same metric/ratio twice: use EITHER progressRing OR progressBar (never both!), and NEVER repeat the headline number inside the top-right badge (use contextual badges like "Today", "7-Day", "{doneCount}/{totalCount}", or deltaBadge instead).
            4. TRUE IPHONE GEOMETRY & SHELLS (DEFAULT preferredFamily TO "medium" unless user asks for small/compact or needs a 2-band large board!):
               - small (158x158, <=3 rows): ONLY when user asks for small/compact; layout:"heroMetric" with 1 crisp metric/countdown + optional full-width bottom actionButton in slots.actions; NO checklist/quickAddRow/bulletList/labeled stepper/barChart>5 bars.
               - medium (338x158, 2.1:1 wide — DEFAULT FOR MOST WIDGETS including quotes, counters, rings, charts, QR cards, and 4-item checklists): layout:"splitRing" renders a true 2-column split (header + metric + actions on left; large 82pt progressRing/activityRings/arc gauge centered on right); layout:"chartCard" pairs header + metric above barChart/sparkline/heatmap/stackedBar; layout:"checklistCard" renders an equal-width 2x2 habit bento grid; or use custom hStack (<=3 rows per column, qrCode size<=76) of surfaceColor bento cards for bespoke tools (QR, dial-in, boarding pass).
               - large (338x345): use ONLY when pairing 2 rich bands (e.g. countdownHero + packing checklist of <=6 items, hero metric + barChart + checklist/calendar); otherwise prefer medium.
            5. PURPOSEFUL INTERACTIVITY:
               - Checklists are directly tappable per item — NEVER add a "+1" actionButton on a checklist widget!
               - Use actionButton (style:"primary") for a single +N increment; use quickAddRow ONLY for 2-3 distinct amounts (e.g. [250, 500]); include an Undo pill (action.type:"undoCounter") ONLY when a counter/score button exists.
               - Seed realistic 55-75% progress (1-2 checklist items done, realistic 7-day series) unless user asks for zero. No instructional filler ("Tap to...").
               - For relativeDate countdowns, compute an exact future ISO8601 UTC timestamp relative to Current UTC (use style:"relative").
            """,
        ]

        if !sourceRules.isEmpty {
            parts.append("Live sources (bind exact sourceId from request): " + sourceRules.joined(separator: "; ") + ".")
        }

        if !isEdit {
            parts.append("""
            Showcase Examples:
            1) Atmospheric Emerald->Teal Hydration (2-column splitRing + crisp ink metric + live computed + Undo):
            {"designBrief":{"palette":"Emerald-to-teal gradient with crisp white ink and mint ring","voice":"rounded","hero":"5 of 8 cups ink headline paired with 82pt mint progressRing","interaction":"Tap +1 cup or +2 cups with live remaining count and Undo"},"spec":{"schemaVersion":1,"id":"w-water","title":"Daily Hydration","kind":"water","surfaceTheme":"emerald","backgroundGradientTo":"teal","accentColor":"mint","fontDesign":"rounded","preferredFamily":"medium","computed":{"remaining":{"op":"max","args":[0,{"$expr":{"op":"sub","args":[{"$bind":"goal"},{"$bind":"cups"}]}}]},"status":{"op":"if","args":[{"$bind":"remaining"},{"$expr":{"op":"concat","args":[{"$bind":"remaining"}," cups to goal"]}},"Daily goal reached"]}},"layout":"splitRing","slots":{"header":{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"drop.fill","size":13,"color":"mint","chip":true},{"type":"text","content":"HYDRATION","style":"kicker","color":"mint"},{"type":"spacer"},{"type":"when","condition":{"op":"numberAtLeast","key":"cups","value":8},"show":{"type":"badge","label":"Done","color":"mint"},"otherwise":{"type":"actionButton","label":"Undo","style":"undoPill","action":{"type":"undoCounter","historyKey":"undoStack"}}}]},"primary":{"type":"vStack","spacing":2,"alignment":"leading","children":[{"type":"text","content":"{cups} of {goal} cups","style":"headline","maxLines":1},{"type":"text","content":"{status}","style":"caption","color":"muted"}]},"secondary":{"type":"progressRing","valueBindKey":"cups","goalBindKey":"goal","unitLabel":"cups","color":"mint"},"actions":{"type":"actionButton","label":"+1 cup","style":"primary","color":"mint","action":{"type":"incrementCounter","counterKey":"cups","step":1,"maxValue":12}}}},"initialSnapshot":{"numbers":{"cups":5,"goal":8}}}
            2) Midnight Slate Telemetry Bar Chart (chartCard + avenirNext + deltaBadge + tracked bars):
            {"designBrief":{"palette":"Deep slate-to-indigo gradient with cyan bars and mint peak highlight","voice":"avenirNext","hero":"31.4 km crisp white metric with +14% delta badge above 7-day barChart","interaction":"Read-only weekly distance breakdown"},"spec":{"schemaVersion":1,"id":"w-run","title":"Weekly Run","kind":"custom","surfaceTheme":"slate","customBgHex":"131826","customBgEndHex":"1E293B","customInkHex":"F8FAFC","gradientDirection":"diagonal","borderStyle":"thin","accentColor":"cyan","fontDesign":"avenirNext","preferredFamily":"medium","layout":"chartCard","slots":{"header":{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"figure.run","size":13,"color":"cyan","chip":true},{"type":"text","content":"WEEKLY RUN","style":"kicker","color":"cyan"},{"type":"spacer"},{"type":"deltaBadge","valueBindKey":"deltaPct","suffix":"%","positiveColor":"mint","negativeColor":"coral"}]},"primary":{"type":"text","content":"{totalKm} km","style":"metric","maxLines":1},"footer":{"type":"text","content":"7-day total","style":"caption","color":"muted"},"secondary":{"type":"barChart","valuesBindKey":"dailyKm","labelsBindKey":"days","maxBars":7,"color":"cyan","highlightColor":"mint"}}},"initialSnapshot":{"numbers":{"totalKm":31.4,"deltaPct":14},"stringArrays":{"days":["M","T","W","T","F","S","S"]},"numberArrays":{"dailyKm":[4.2,5.4,2.1,6.5,4.0,7.2,2.0]}}}
            3) Warm Editorial Linen Checklist (checklistCard + warm cream gradient + countWhere + 2x2 bento tiles):
            {"designBrief":{"palette":"Warm editorial linen paper gradient with deep espresso ink and teal checks","voice":"rounded","hero":"2x2 equal-width habit tiles under segmented progress dots","interaction":"Tap any habit tile to toggle completion and live 2/4 badge"},"spec":{"schemaVersion":1,"id":"w-morning","title":"Morning Ritual","kind":"custom","surfaceTheme":"cream","customBgHex":"FBF7EE","customBgEndHex":"F2EAD7","customInkHex":"1C1917","gradientDirection":"vertical","borderStyle":"inset","accentColor":"teal","fontDesign":"rounded","preferredFamily":"medium","computed":{"doneCount":{"op":"countWhere","args":[{"$bind":"habits"},true]},"totalCount":{"op":"length","args":[{"$bind":"habits"}]}},"layout":"checklistCard","slots":{"header":{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"sun.max.fill","size":13,"color":"amber","chip":true},{"type":"text","content":"MORNING RITUAL","style":"kicker","color":"teal"},{"type":"spacer"},{"type":"badge","label":"{doneCount} of {totalCount}","color":"teal"}]},"secondary":{"type":"dotMatrix","totalDots":4,"completedBindKey":"doneCount","totalBindKey":"totalCount","color":"teal"},"primary":{"type":"checklist","itemsBindKey":"habits","checkedColor":"teal"}}},"initialSnapshot":{"checklists":{"habits":[{"label":"Hydrate","done":true},{"label":"10m Mobility","done":true},{"label":"Meditate","done":false},{"label":"Top 3 Plan","done":false}]}}}
            4) Twilight Voyage Countdown + Packing List (Large countdownHero + cobalt->plum gradient + no bogus button):
            {"designBrief":{"palette":"Twilight cobalt-to-plum gradient with warm amber accents","voice":"futura","hero":"18 days display countdown above tappable packing checklist","interaction":"Tap packing rows directly; live remaining items subtitle"},"spec":{"schemaVersion":1,"id":"w-tokyo","title":"Tokyo Trip","kind":"launch","surfaceTheme":"cobalt","backgroundGradientTo":"plum","accentColor":"amber","fontDesign":"futura","preferredFamily":"large","computed":{"doneCount":{"op":"countWhere","args":[{"$bind":"packing"},true]},"totalCount":{"op":"length","args":[{"$bind":"packing"}]},"leftCount":{"op":"sub","args":[{"$bind":"totalCount"},{"$bind":"doneCount"}]},"packStatus":{"op":"if","args":[{"$bind":"leftCount"},{"$expr":{"op":"concat","args":[{"$bind":"leftCount"}," items left to pack"]}},"All packed & ready"]}},"layout":"countdownHero","slots":{"header":{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"airplane.departure","size":13,"color":"amber","chip":true},{"type":"text","content":"TOKYO VOYAGE","style":"kicker","color":"amber"},{"type":"spacer"},{"type":"badge","label":"{doneCount}/{totalCount} packed","color":"cyan"}]},"primary":{"type":"vStack","spacing":3,"alignment":"leading","children":[{"type":"relativeDate","timestampBindKey":"tripDate","style":"relative","fallbackText":"18 days"},{"type":"text","content":"{packStatus}","style":"caption","color":"muted"}]},"secondary":{"type":"checklist","itemsBindKey":"packing","checkedColor":"mint"}}},"initialSnapshot":{"timestamps":{"tripDate":"2027-01-11T09:00:00Z"},"checklists":{"packing":[{"label":"Passport & QR","done":true},{"label":"JR Rail Pass","done":true},{"label":"Power adapter","done":false},{"label":"Camera batteries","done":false},{"label":"Walking shoes","done":false}]}}}
            5) Bespoke Frosted Bento Card (custom 2-column surfaceColor bento sub-card + menlo + stepper + statePicker):
            {"designBrief":{"palette":"Rich espresso-charcoal gradient with warm amber accents and frosted inner bento card","voice":"menlo","hero":"Split dial-in station: dose/yield ratio card left + stepper & taste selector right","interaction":"Adjust dose grams via stepper and log shot taste profile"},"spec":{"schemaVersion":1,"id":"w-espresso","title":"Espresso Dial-In","kind":"custom","surfaceTheme":"obsidian","customBgHex":"1A1412","customBgEndHex":"29201B","customInkHex":"FAF5F0","gradientDirection":"diagonal","borderStyle":"thin","accentColor":"amber","fontDesign":"menlo","preferredFamily":"medium","computed":{"yieldG":{"op":"mul","args":[{"$bind":"dose"},2]}},"rootNode":{"type":"vStack","spacing":7,"alignment":"leading","children":[{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"cup.and.saucer.fill","size":13,"color":"amber","chip":true},{"type":"text","content":"DIAL-IN LAB","style":"kicker","color":"amber"},{"type":"spacer"},{"type":"badge","label":"1:2 Ratio","color":"amber"}]},{"type":"hStack","spacing":10,"children":[{"type":"vStack","spacing":2,"alignment":"leading","surfaceColor":"amber","children":[{"type":"text","content":"{dose}g : {yieldG}g","style":"headline","maxLines":1},{"type":"text","content":"28s · 93°C","style":"caption","color":"muted"}]},{"type":"vStack","spacing":6,"alignment":"leading","children":[{"type":"stepper","counterKey":"dose","step":0.5,"minValue":14,"maxValue":22,"unitLabel":"g","color":"amber"},{"type":"statePicker","stateKey":"taste","options":["Sour","Sweet","Bitter"],"color":"mint"}]}]}]}},"initialSnapshot":{"strings":{"taste":"Sweet"},"numbers":{"dose":18}}}
            6) Court-Lime Scoreboard (lime + 2 semantic scoreGrid hues + Undo):
            {"designBrief":{"palette":"Vibrant court lime surface with emerald Wins and coral Losses tiles","voice":"rounded","hero":"Full-height dual tap-to-score tiles with live Undo","interaction":"Tap Wins or Losses tile to increment; Undo reverses last point"},"spec":{"schemaVersion":1,"id":"w-pickle","title":"Pickleball","kind":"pickleball","surfaceTheme":"lime","accentColor":"green","fontDesign":"rounded","preferredFamily":"medium","rootNode":{"type":"vStack","spacing":6,"alignment":"leading","children":[{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"figure.pickleball","size":13,"color":"green","chip":true},{"type":"text","content":"PICKLEBALL","style":"kicker","color":"green"},{"type":"spacer"},{"type":"actionButton","label":"Undo","style":"undoPill","action":{"type":"undoCounter","historyKey":"undoStack"}}]},{"type":"scoreGrid","left":{"label":"Wins","bindKey":"wins","color":"green","action":{"type":"incrementCounter","counterKey":"wins","step":1,"maxValue":99}},"right":{"label":"Losses","bindKey":"losses","color":"coral","action":{"type":"incrementCounter","counterKey":"losses","step":1,"maxValue":99}}}]}},"initialSnapshot":{"numbers":{"wins":6,"losses":3}}}
            """)
        }

        return parts.joined(separator: "\n")
    }

    public static let repairContract = """
    Fix EVERY listed error/quality issue in the WidgetSpec JSON while keeping the user's intent. Output raw JSON only (no markdown/prose): {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>} (edits: {"specPatch":{...},"snapshotPatch":{...}}).
    schemaVersion: 1; title <= 32 chars.
    STRICT computed syntax: EVERY operand MUST be a literal, {"$bind":"key"}, or {"$expr":{"op":"...","args":[...]}}. NEVER write raw {"op":...} inside args or bare key strings. countWhere ONLY targets checklists (initialSnapshot.checklists).
    Populate EVERY bindKey, valuesBindKey, itemsBindKey, timestampBindKey, and {placeholder} in initialSnapshot (or computed).
    Sizes: small(158x158, ~132x132pt, <=3 rows, no quickAddRow/checklist/bulletList), medium(338x158, ~312x132pt, split horizontal, activityRings size<=74, no redundant ring+bar), large(338x345, 2 clear bands).
    surfaceTheme: adaptive|obsidian|slate|cream|cobalt|berry|lime|teal|sky|amber|plum|emerald.
    ColorToken: ink|muted|accent|blue|indigo|purple|pink|coral|red|orange|amber|yellow|lime|green|mint|teal|cyan.
    fontDesign: system|rounded|serif|monospaced|avenirNext|futura|georgia|helveticaNeue|americanTypewriter|menlo|copperplate|optima.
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
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let str = try c.decode(String.self)
            let f1 = ISO8601DateFormatter()
            f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let dt = f1.date(from: str) { return dt }
            let f2 = ISO8601DateFormatter()
            f2.formatOptions = [.withInternetDateTime]
            if let dt = f2.date(from: str) { return dt }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid ISO8601 date '\(str)'")
        }
        return d
    }

    private static func formatDecodingError(_ error: Error) -> String {
        guard let dec = error as? DecodingError else {
            return String(describing: error)
        }
        switch dec {
        case .keyNotFound(let key, let ctx):
            return "Missing key '\(key.stringValue)' at \(codingPathString(ctx.codingPath)): \(ctx.debugDescription)"
        case .typeMismatch(let type, let ctx):
            return "Type mismatch (expected \(type)) at \(codingPathString(ctx.codingPath)): \(ctx.debugDescription)"
        case .valueNotFound(let type, let ctx):
            return "Missing value (\(type)) at \(codingPathString(ctx.codingPath)): \(ctx.debugDescription)"
        case .dataCorrupted(let ctx):
            return "Invalid data at \(codingPathString(ctx.codingPath)): \(ctx.debugDescription)"
        @unknown default:
            return String(describing: dec)
        }
    }

    private static func codingPathString(_ path: [CodingKey]) -> String {
        path.isEmpty ? "root" : path.map(\.stringValue).joined(separator: ".")
    }

    public static func parseBuildResult(_ raw: String) throws -> WidgetBuildResult {
        try parseBuildResult(raw, baseSpec: nil, prompt: nil)
    }

    public static func parseBuildResult(_ raw: String, baseSpec: WidgetSpec?, prompt: String? = nil) throws -> WidgetBuildResult {
        let normalizedRaw = WidgetSpecNormalizer.normalize(raw: raw, isEdit: baseSpec != nil, prompt: prompt)
        guard let json = extractJSONObject(normalizedRaw) else { throw AIServiceError.malformedJSON("no JSON object found") }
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
            catch { throw AIServiceError.malformedJSON(formatDecodingError(error)) }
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
            catch { throw AIServiceError.malformedJSON(formatDecodingError(error)) }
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
