import Foundation

// LLD §4.2 — Strict validator run on every LLM response & imported template.
public enum ValidationError: Error, Equatable, Sendable {
    case unsupportedSchema(Int)
    case treeTooDeep(depth: Int)
    case tooManyNodes(count: Int)
    case titleTooLong(count: Int)
    case fontTooSmall(points: Double)
    case insecureURL(String)
    case domainNotAllowed(String)
    case tapAgainRequired(actionId: String)
    case blockedMutatingTool(String)
    case invalidNodeParameter(String)
    public var message: String {
        switch self {
        case .unsupportedSchema(let v): return "Unsupported schemaVersion \(v); expected \(WidgetSpecMigrator.currentVersion)."
        case .treeTooDeep(let d): return "Widget tree depth \(d) exceeds max 6."
        case .tooManyNodes(let c): return "Widget node count \(c) exceeds max 40."
        case .titleTooLong(let c): return "Widget title is \(c) chars; max 32."
        case .fontTooSmall(let p): return "Font size \(p)pt is below the 11pt minimum."
        case .insecureURL(let u): return "URL '\(u)' must use https://."
        case .domainNotAllowed(let d): return "Domain '\(d)' is not in allowedDomains."
        case .tapAgainRequired(let a): return "Write action '\(a)' requires requiresTapAgain == true."
        case .blockedMutatingTool(let t): return "Mutating MCP tool '\(t)' is blocked by read-only policy."
        case .invalidNodeParameter(let d): return "Invalid widget parameter: \(d)"
        }
    }
}

public enum WidgetSpecValidator {
    public static let maxDepth = 6
    public static let maxNodes = 40
    public static let maxComponents = 16
    public static let maxComputed = 12
    public static let maxComputedDepth = 6
    public static let maxComputedNodes = 24
    public static let minFontPoints: Double = 11

    /// Validates and returns a repaired copy (HealthKit cadence forced per LLD §4.2.6).
    public static func validate(_ spec: WidgetSpec) throws -> WidgetSpec {
        var spec = spec
        guard spec.schemaVersion == WidgetSpecMigrator.currentVersion else {
            throw ValidationError.unsupportedSchema(spec.schemaVersion)
        }
        guard spec.title.count <= 32 else { throw ValidationError.titleTooLong(count: spec.title.count) }
        guard spec.components.count <= maxComponents else {
            throw ValidationError.invalidNodeParameter("components max \(maxComponents) definitions")
        }
        for name in spec.components.keys where !isValidComponentName(name) {
            throw ValidationError.invalidNodeParameter("component name '\(name)' must match [A-Za-z][A-Za-z0-9_-]{0,39}")
        }

        var expansionBudget = maxNodes
        let expandedRoot = try expandComponents(spec.rootNode, definitions: spec.components, stack: [], budget: &expansionBudget)
        // Check unused definitions too; invalid fragments should not be stored for later use.
        for definition in spec.components.values {
            var definitionBudget = maxNodes
            let expandedDefinition = try expandComponents(definition, definitions: spec.components, stack: [], budget: &definitionBudget)
            let definitionDepth = treeDepth(expandedDefinition)
            guard definitionDepth <= maxDepth else { throw ValidationError.treeTooDeep(depth: definitionDepth) }
            let definitionCount = nodeCount(expandedDefinition)
            guard definitionCount <= maxNodes else { throw ValidationError.tooManyNodes(count: definitionCount) }
            try validateNode(expandedDefinition)
        }

        let depth = treeDepth(expandedRoot)
        guard depth <= maxDepth else { throw ValidationError.treeTooDeep(depth: depth) }
        let count = nodeCount(expandedRoot)
        guard count <= maxNodes else { throw ValidationError.tooManyNodes(count: count) }

        if let summary = spec.accessorySummary {
            guard !summary.title.isEmpty, summary.title.count <= 40 else {
                throw ValidationError.invalidNodeParameter("accessorySummary.title must be 1...40 chars")
            }
            if let sym = summary.sfSymbol, !isValidSFSymbol(sym) {
                throw ValidationError.invalidNodeParameter("invalid accessorySummary.sfSymbol '\(sym)'")
            }
        }

        // HealthKit widgets: local + whenUnlocked (LLD §4.2.6).
        if spec.dataSourceBindings.contains(where: { $0.sourceType == .healthKit }) {
            spec.refreshPolicy.cadence = .whenUnlocked
            spec.refreshPolicy.mode = .local
        }
        for binding in spec.dataSourceBindings {
            if let fieldMap = binding.fieldMap {
                guard fieldMap.count <= 24 else {
                    throw ValidationError.invalidNodeParameter("dataSourceBindings.fieldMap max 24 entries")
                }
                for (key, path) in fieldMap {
                    let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
                    let p = path.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !k.isEmpty, k.count <= 160, !p.isEmpty, p.count <= 160 else {
                        throw ValidationError.invalidNodeParameter("dataSourceBindings.fieldMap keys and paths must be 1...160 chars")
                    }
                }
            }
        }

        try validateNode(expandedRoot)

        var actions: [WidgetAction] = []
        collectActions(expandedRoot, into: &actions)

        // Validate designer layout shell slots (component expansion, depth, shared node budget, actions).
        if let slots = spec.slots, !slots.isEmpty {
            var totalSlotNodes = 0
            for (slotName, slotNode) in slots.allNodes {
                var slotBudget = maxNodes
                let expandedSlot = try expandComponents(slotNode, definitions: spec.components, stack: [], budget: &slotBudget)
                let slotDepth = treeDepth(expandedSlot)
                guard slotDepth <= maxDepth else { throw ValidationError.treeTooDeep(depth: slotDepth) }
                totalSlotNodes += nodeCount(expandedSlot)
                guard totalSlotNodes <= maxNodes else { throw ValidationError.tooManyNodes(count: totalSlotNodes) }
                try validateNode(expandedSlot)
                collectActions(expandedSlot, into: &actions)
                _ = slotName
            }
        }

        // Validate safe computed expressions (keys, bounds, depth, node count, cycles).
        if let computed = spec.computed, !computed.isEmpty {
            try validateComputed(computed)
        }
        for action in actions {
            switch action {
            case .openURL(let template, let host):
                guard template.lowercased().hasPrefix("https://"),
                      let components = URLComponents(string: template),
                      components.scheme?.lowercased() == "https" else {
                    throw ValidationError.insecureURL(template)
                }
                guard let actualHost = components.host?.lowercased(),
                      !actualHost.isEmpty,
                      actualHost == host.lowercased(),
                      spec.allowedDomains.contains(where: { $0.lowercased() == actualHost }) else {
                    throw ValidationError.domainNotAllowed(components.host ?? host)
                }
            case .confirmableWrite(let actionId, let tool, let tapAgain):
                if spec.confirmWriteActions && !tapAgain { throw ValidationError.tapAgainRequired(actionId: actionId) }
                if spec.dataSourceBindings.contains(where: { $0.sourceType == .remoteMCP && $0.readOnly }),
                   isMutatingToolName(tool) {
                    throw ValidationError.blockedMutatingTool(tool)
                }
            case .incrementCounter(_, let step, let minV, let maxV, _):
                guard step.isFinite && step != 0 && abs(step) <= 10_000 else {
                    throw ValidationError.invalidNodeParameter("incrementCounter.step must be finite, non-zero, and <= 10000")
                }
                if let minV, let maxV, maxV <= minV {
                    throw ValidationError.invalidNodeParameter("incrementCounter.maxValue must be > minValue")
                }
            case .toggleFlag(let key):
                guard !key.isEmpty else {
                    throw ValidationError.invalidNodeParameter("toggleFlag.flagKey must not be empty")
                }
            case .cycleState(let key, let options):
                guard !key.isEmpty, (2...6).contains(options.count), options.allSatisfy({ (1...20).contains($0.count) }) else {
                    throw ValidationError.invalidNodeParameter("cycleState requires non-empty stateKey and 2...6 options (1...20 chars)")
                }
            case .setState(let key, let value):
                guard !key.isEmpty, (1...20).contains(value.count) else {
                    throw ValidationError.invalidNodeParameter("setState requires non-empty stateKey and value (1...20 chars)")
                }
            case .refreshData:
                break
            default: break
            }
        }
        // Typography floor: every text node style >= 11pt by token construction; double-check styles.
        for style in textStyles(expandedRoot) where style.pointSize < minFontPoints {
            throw ValidationError.fontTooSmall(points: style.pointSize)
        }
        return spec
    }

    private static func validateNode(_ node: WidgetNode) throws {
        switch node {
        case .when(let condition, _, _):
            var expressionBudget = 32
            try validateExpression(condition, depth: 1, budget: &expressionBudget)
        case .dotMatrix(let totalDots, _, _, _):
            guard (1...20).contains(totalDots) else {
                throw ValidationError.invalidNodeParameter("dotMatrix.totalDots \(totalDots) must be 1...20")
            }
        case .grid(let columns, _, _):
            guard (1...4).contains(columns) else {
                throw ValidationError.invalidNodeParameter("grid.columns \(columns) must be 1...4")
            }
        case .barChart(_, _, let maxBars, _, _, let barColors):
            if let maxBars, !(2...14).contains(maxBars) {
                throw ValidationError.invalidNodeParameter("barChart.maxBars \(maxBars) must be 2...14")
            }
            if let barColors, barColors.count > 14 {
                throw ValidationError.invalidNodeParameter("barChart.barColors max 14 entries")
            }
        case .text(_, _, let maxLines, _, _):
            if let maxLines, !(1...6).contains(maxLines) {
                throw ValidationError.invalidNodeParameter("text.maxLines \(maxLines) must be 1...6")
            }
        case .icon(let sfSymbol, let size, _, _):
            guard isValidSFSymbol(sfSymbol) else {
                throw ValidationError.invalidNodeParameter("icon.sfSymbol '\(sfSymbol)' is invalid")
            }
            if let size, !(10...64).contains(size) {
                throw ValidationError.invalidNodeParameter("icon.size \(size) must be 10...64")
            }
        case .actionButton(let label, _, _, _):
            guard !label.isEmpty, label.count <= 28 else {
                throw ValidationError.invalidNodeParameter("actionButton.label must be 1...28 chars")
            }
        case .badge(let label, _, _):
            guard !label.isEmpty, label.count <= 32 else {
                throw ValidationError.invalidNodeParameter("badge.label must be 1...32 chars")
            }
        case .bulletList(_, let fallbackItems):
            guard fallbackItems.count <= 8 else {
                throw ValidationError.invalidNodeParameter("bulletList.fallbackItems max 8 items")
            }
        case .familyFilter(let families, _):
            guard !families.isEmpty else {
                throw ValidationError.invalidNodeParameter("familyFilter.families must not be empty")
            }
        case .image(let urlBindKey, let url, let width, let height, let cornerRadius, _, _, let fallbackSymbol):
            guard (urlBindKey?.isEmpty == false) || (url?.isEmpty == false) else {
                throw ValidationError.invalidNodeParameter("image requires urlBindKey or url")
            }
            if let url, !url.isEmpty {
                guard url.lowercased().hasPrefix("https://"),
                      let comp = URLComponents(string: url),
                      comp.scheme?.lowercased() == "https",
                      !(comp.host ?? "").isEmpty else {
                    throw ValidationError.insecureURL(url)
                }
            }
            if let width, !(16...360).contains(width) {
                throw ValidationError.invalidNodeParameter("image.width \(width) must be 16...360")
            }
            if let height, !(16...360).contains(height) {
                throw ValidationError.invalidNodeParameter("image.height \(height) must be 16...360")
            }
            if let cornerRadius, !(0...180).contains(cornerRadius) {
                throw ValidationError.invalidNodeParameter("image.cornerRadius \(cornerRadius) must be 0...180")
            }
            if let fallbackSymbol, !isValidSFSymbol(fallbackSymbol) {
                throw ValidationError.invalidNodeParameter("image.fallbackSymbol '\(fallbackSymbol)' is invalid")
            }
        case .qrCode(let content, let bindKey, let size, _):
            guard !content.isEmpty || (bindKey?.isEmpty == false) else {
                throw ValidationError.invalidNodeParameter("qrCode requires content or bindKey")
            }
            guard content.count <= 512 else {
                throw ValidationError.invalidNodeParameter("qrCode.content max 512 chars")
            }
            if let size, !(36...220).contains(size) {
                throw ValidationError.invalidNodeParameter("qrCode.size \(size) must be 36...220")
            }
        case .mapSnapshot(let latKey, let lonKey, let lat, let lon, let label, let width, let height, let cornerRadius):
            guard (lat != nil && lon != nil) || ((latKey?.isEmpty == false) && (lonKey?.isEmpty == false)) else {
                throw ValidationError.invalidNodeParameter("mapSnapshot requires coordinates or latBindKey+lonBindKey")
            }
            if let lat, !(-90...90).contains(lat) {
                throw ValidationError.invalidNodeParameter("mapSnapshot.latitude must be -90...90")
            }
            if let lon, !(-180...180).contains(lon) {
                throw ValidationError.invalidNodeParameter("mapSnapshot.longitude must be -180...180")
            }
            if let label, label.count > 40 {
                throw ValidationError.invalidNodeParameter("mapSnapshot.label max 40 chars")
            }
            if let width, !(40...360).contains(width) {
                throw ValidationError.invalidNodeParameter("mapSnapshot.width \(width) must be 40...360")
            }
            if let height, !(40...240).contains(height) {
                throw ValidationError.invalidNodeParameter("mapSnapshot.height \(height) must be 40...240")
            }
            if let cornerRadius, !(0...40).contains(cornerRadius) {
                throw ValidationError.invalidNodeParameter("mapSnapshot.cornerRadius \(cornerRadius) must be 0...40")
            }
        case .sparkline(let valuesKey, _, _, let height):
            guard !valuesKey.isEmpty else {
                throw ValidationError.invalidNodeParameter("sparkline.valuesBindKey must not be empty")
            }
            if let height, !(16...120).contains(height) {
                throw ValidationError.invalidNodeParameter("sparkline.height \(height) must be 16...120")
            }
        case .gauge(let valueKey, let minV, let maxV, let label, let unit, _, _):
            guard !valueKey.isEmpty, minV.isFinite, maxV.isFinite, maxV > minV else {
                throw ValidationError.invalidNodeParameter("gauge requires valueBindKey and maxValue > minValue")
            }
            if let label, label.count > 24 {
                throw ValidationError.invalidNodeParameter("gauge.label max 24 chars")
            }
            if let unit, unit.count > 16 {
                throw ValidationError.invalidNodeParameter("gauge.unitLabel max 16 chars")
            }
        case .activityRings(let rings, let size):
            guard (1...3).contains(rings.count),
                  rings.allSatisfy({ !$0.valueBindKey.isEmpty && !$0.goalBindKey.isEmpty && $0.label.count <= 20 }) else {
                throw ValidationError.invalidNodeParameter("activityRings requires 1...3 valid rings")
            }
            if let size, !(36...140).contains(size) {
                throw ValidationError.invalidNodeParameter("activityRings.size \(size) must be 36...140")
            }
        case .heatmap(let valuesKey, let columns, _, let maxIntensity):
            guard !valuesKey.isEmpty, (3...14).contains(columns) else {
                throw ValidationError.invalidNodeParameter("heatmap requires valuesBindKey and columns 3...14")
            }
            if let maxIntensity, !(maxIntensity.isFinite && maxIntensity > 0) {
                throw ValidationError.invalidNodeParameter("heatmap.maxIntensity must be > 0")
            }
        case .stackedBar(let segments, let height, _):
            guard (2...6).contains(segments.count),
                  segments.allSatisfy({ !$0.label.isEmpty && $0.label.count <= 24 && !$0.valueBindKey.isEmpty }) else {
                throw ValidationError.invalidNodeParameter("stackedBar requires 2...6 valid segments")
            }
            if let height, !(6...28).contains(height) {
                throw ValidationError.invalidNodeParameter("stackedBar.height \(height) must be 6...28")
            }
        case .deltaBadge(let valueKey, let suffix, _, _):
            guard !valueKey.isEmpty else {
                throw ValidationError.invalidNodeParameter("deltaBadge.valueBindKey must not be empty")
            }
            if let suffix, suffix.count > 12 {
                throw ValidationError.invalidNodeParameter("deltaBadge.suffix max 12 chars")
            }
        case .toggleButton(let label, let stateKey, let onLabel, let offLabel, _, _, let icon):
            guard !label.isEmpty, label.count <= 28, !stateKey.isEmpty else {
                throw ValidationError.invalidNodeParameter("toggleButton requires label (1...28) and stateKey")
            }
            if let onLabel, onLabel.count > 16 {
                throw ValidationError.invalidNodeParameter("toggleButton.onLabel max 16 chars")
            }
            if let offLabel, offLabel.count > 16 {
                throw ValidationError.invalidNodeParameter("toggleButton.offLabel max 16 chars")
            }
            if let icon, !isValidSFSymbol(icon) {
                throw ValidationError.invalidNodeParameter("toggleButton.icon '\(icon)' is invalid")
            }
        case .stepper(let counterKey, let label, let step, let minV, let maxV, let unit, _):
            guard !counterKey.isEmpty, step.isFinite, step > 0, step <= 10_000 else {
                throw ValidationError.invalidNodeParameter("stepper requires counterKey and step in 0<...<=10000")
            }
            if let minV, let maxV, maxV <= minV {
                throw ValidationError.invalidNodeParameter("stepper.maxValue must be > minValue")
            }
            if let label, label.count > 24 {
                throw ValidationError.invalidNodeParameter("stepper.label max 24 chars")
            }
            if let unit, unit.count > 16 {
                throw ValidationError.invalidNodeParameter("stepper.unitLabel max 16 chars")
            }
        case .quickAddRow(let counterKey, let amounts, let unit, _, _):
            guard !counterKey.isEmpty,
                  (2...4).contains(amounts.count),
                  amounts.allSatisfy({ $0.isFinite && $0 != 0 && abs($0) <= 10_000 }) else {
                throw ValidationError.invalidNodeParameter("quickAddRow requires counterKey and 2...4 non-zero finite amounts")
            }
            if let unit, unit.count > 12 {
                throw ValidationError.invalidNodeParameter("quickAddRow.unitLabel max 12 chars")
            }
        case .statePicker(let stateKey, let options, _):
            guard !stateKey.isEmpty,
                  (2...6).contains(options.count),
                  options.allSatisfy({ (1...20).contains($0.count) }) else {
                throw ValidationError.invalidNodeParameter("statePicker requires stateKey and 2...6 options (1...20 chars)")
            }
        case .refreshButton(let label, _):
            if let label, label.count > 24 {
                throw ValidationError.invalidNodeParameter("refreshButton.label max 24 chars")
            }
        default:
            break
        }
        for child in node.children {
            try validateNode(child)
        }
    }

    private static func validateExpression(_ expression: WidgetExpression, depth: Int, budget: inout Int) throws {
        guard depth <= 8, budget > 0 else {
            throw ValidationError.invalidNodeParameter("when.condition exceeds expression depth or node limit")
        }
        budget -= 1
        switch expression {
        case .exists(let key), .stringEquals(let key, _), .numberAtLeast(let key, _), .numberAtMost(let key, _):
            guard isValidBindingKey(key) else {
                throw ValidationError.invalidNodeParameter("when.condition keys must be 1...80 alphanumeric, underscore, dot, or hyphen characters")
            }
            switch expression {
            case .stringEquals(_, let value):
                guard value.count <= 160 else {
                    throw ValidationError.invalidNodeParameter("when.condition string values max 160 characters")
                }
            case .numberAtLeast(_, let value), .numberAtMost(_, let value):
                guard value.isFinite else {
                    throw ValidationError.invalidNodeParameter("when.condition numeric values must be finite")
                }
            default:
                break
            }
        case .allOf(let conditions), .anyOf(let conditions):
            guard (2...6).contains(conditions.count) else {
                throw ValidationError.invalidNodeParameter("when.condition allOf/anyOf require 2...6 conditions")
            }
            for condition in conditions {
                try validateExpression(condition, depth: depth + 1, budget: &budget)
            }
        case .not(let condition):
            try validateExpression(condition, depth: depth + 1, budget: &budget)
        }
    }

    private static func expandComponents(
        _ node: WidgetNode,
        definitions: [String: WidgetNode],
        stack: [String],
        budget: inout Int
    ) throws -> WidgetNode {
        guard budget > 0 else {
            throw ValidationError.tooManyNodes(count: maxNodes + 1)
        }
        budget -= 1
        if case .component(let name) = node {
            guard isValidComponentName(name), let definition = definitions[name] else {
                throw ValidationError.invalidNodeParameter("unknown component '\(name)'")
            }
            guard !stack.contains(name) else {
                throw ValidationError.invalidNodeParameter("component cycle: \((stack + [name]).joined(separator: " -> "))")
            }
            guard stack.count < maxDepth else {
                throw ValidationError.invalidNodeParameter("component reference depth exceeds max \(maxDepth)")
            }
            return try expandComponents(definition, definitions: definitions, stack: stack + [name], budget: &budget)
        }
        return try node.mapChildren {
            try expandComponents($0, definitions: definitions, stack: stack, budget: &budget)
        }
    }

    private static func isValidComponentName(_ name: String) -> Bool {
        guard let first = name.unicodeScalars.first,
              ((65...90).contains(first.value) || (97...122).contains(first.value)),
              name.count <= 40 else { return false }
        return name.unicodeScalars.dropFirst().allSatisfy {
            (65...90).contains($0.value) || (97...122).contains($0.value) ||
                (48...57).contains($0.value) || $0 == "_" || $0 == "-"
        }
    }

    private static func isValidBindingKey(_ key: String) -> Bool {
        guard (1...80).contains(key.count) else { return false }
        return key.unicodeScalars.allSatisfy {
            (48...57).contains($0.value) || (65...90).contains($0.value) ||
                (97...122).contains($0.value) || $0 == "_" || $0 == "." || $0 == "-"
        }
    }

    private static func isValidSFSymbol(_ symbol: String) -> Bool {
        guard !symbol.isEmpty, symbol.count <= 64 else { return false }
        return symbol.unicodeScalars.allSatisfy {
            ($0.value >= 48 && $0.value <= 57) || // 0-9
            ($0.value >= 65 && $0.value <= 90) || // A-Z
            ($0.value >= 97 && $0.value <= 122) || // a-z
            $0 == "." || $0 == "_" || $0 == "-"
        }
    }

    private static func collectTextStyles(_ node: WidgetNode, into sink: inout [TextStyleToken]) {
        if case .text(_, let style, _, _, _) = node { sink.append(style) }
        node.children.forEach { collectTextStyles($0, into: &sink) }
    }
    private static func textStyles(_ node: WidgetNode) -> [TextStyleToken] {
        var out: [TextStyleToken] = []
        collectTextStyles(node, into: &out)
        return out
    }

    public static func treeDepth(_ node: WidgetNode) -> Int {
        guard !node.children.isEmpty else { return 1 }
        return 1 + node.children.map(treeDepth).max()!
    }

    public static func nodeCount(_ node: WidgetNode) -> Int {
        1 + node.children.reduce(0) { $0 + nodeCount($1) }
    }

    private static func collectActions(_ node: WidgetNode, into out: inout [WidgetAction]) {
        switch node {
        case .actionButton(_, _, _, let a): out.append(a)
        case .scoreGrid(let l, let r): out.append(l.action); out.append(r.action)
        default: break
        }
        node.children.forEach { collectActions($0, into: &out) }
    }

    private static func validateComputed(_ computed: [String: WidgetComputedExpression]) throws {
        guard computed.count <= maxComputed else {
            throw ValidationError.invalidNodeParameter("computed max \(maxComputed) entries")
        }
        for (key, expr) in computed {
            guard isValidComputedKey(key) else {
                throw ValidationError.invalidNodeParameter("computed key '\(key)' must match [A-Za-z][A-Za-z0-9_]{0,31}")
            }
            let depth = expr.depth()
            guard depth <= maxComputedDepth else {
                throw ValidationError.invalidNodeParameter("computed '\(key)' depth \(depth) exceeds max \(maxComputedDepth)")
            }
            let nodes = expr.nodeCount()
            guard nodes <= maxComputedNodes else {
                throw ValidationError.invalidNodeParameter("computed '\(key)' node count \(nodes) exceeds max \(maxComputedNodes)")
            }
            try validateComputedExpr(expr, key: key)
        }
        // Detect cycles among computed keys.
        var visiting: Set<String> = []
        var visited: Set<String> = []
        func dfs(_ key: String) throws {
            if visited.contains(key) { return }
            if visiting.contains(key) {
                throw ValidationError.invalidNodeParameter("computed cycle involving '\(key)'")
            }
            guard let expr = computed[key] else { return }
            visiting.insert(key)
            var deps: Set<String> = []
            expr.referencedKeys(into: &deps)
            for dep in deps where computed[dep] != nil {
                try dfs(dep)
            }
            visiting.remove(key)
            visited.insert(key)
        }
        for key in computed.keys { try dfs(key) }
    }

    private static func validateComputedExpr(_ expr: WidgetComputedExpression, key: String) throws {
        guard expr.args.count <= 6 else {
            throw ValidationError.invalidNodeParameter("computed '\(key)' op '\(expr.op.rawValue)' max 6 args")
        }
        for arg in expr.args {
            switch arg {
            case .number(let n):
                guard n.isFinite else {
                    throw ValidationError.invalidNodeParameter("computed '\(key)' contains non-finite number")
                }
            case .string(let s):
                guard s.count <= 64 else {
                    throw ValidationError.invalidNodeParameter("computed '\(key)' string literal exceeds 64 chars")
                }
            case .bind(let b):
                guard isValidBindingKey(b) else {
                    throw ValidationError.invalidNodeParameter("computed '\(key)' invalid bind key '\(b)'")
                }
            case .expr(let nested):
                try validateComputedExpr(nested, key: key)
            case .bool, .null:
                break
            }
        }
    }

    private static func isValidComputedKey(_ key: String) -> Bool {
        guard (1...32).contains(key.count) else { return false }
        let scalars = Array(key.unicodeScalars)
        guard let first = scalars.first,
              (65...90).contains(first.value) || (97...122).contains(first.value) else { return false }
        return scalars.allSatisfy {
            (48...57).contains($0.value) || (65...90).contains($0.value) || (97...122).contains($0.value) || $0 == "_"
        }
    }

    public static func isMutatingToolName(_ name: String) -> Bool {
        let prefixes = ["create_", "update_", "delete_", "post_", "send_", "write_", "mutate_"]
        return prefixes.contains { name.lowercased().hasPrefix($0) }
    }
}
