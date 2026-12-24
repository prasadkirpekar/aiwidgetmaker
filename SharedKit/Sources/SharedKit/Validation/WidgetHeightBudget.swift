import Foundation

/// Single-source-of-truth height budget estimator aligned with `DeclarativeWidgetView`
/// and standard iPhone WidgetKit bounds (`158×158` S, `338×158` M, `338×345` L).
public enum WidgetHeightBudget {
    public static func maxContentHeight(
        for family: WidgetFamilySize,
        usesShell: Bool = false,
        preferredFamily: WidgetFamilySize? = nil
    ) -> Double {
        let padV: Double = family == .small
            ? 14
            : ((usesShell || family == .large) ? 16 : (preferredFamily == .large ? 13.5 : 15))
        return Double(family.referenceSize.height) - padV * 2
    }

    public static func estimatedContentHeight(of spec: WidgetSpec, family: WidgetFamilySize) -> Double {
        if let layout = spec.layout, layout != .custom, let slots = spec.slots, !slots.isEmpty {
            // 2-column Medium splitRing: left column (header + primary + actions) sits beside the hero ring!
            if family == .medium && layout == .splitRing, let s = slots.secondary {
                var leftParts: [Double] = []
                if let h = slots.header { leftParts.append(estimateNode(h, family: family, components: spec.components)) }
                if let p = slots.primary { leftParts.append(estimateNode(p, family: family, components: spec.components)) }
                if let a = slots.actions {
                    leftParts.append(estimateNode(a, family: family, components: spec.components))
                } else if let h = slots.header, !containsInteractiveButton(h), let f = slots.footer {
                    leftParts.append(estimateNode(f, family: family, components: spec.components))
                }
                let leftH = leftParts.reduce(0, +) + Double(max(0, leftParts.count - 1)) * 5.0
                let rightH = max(82.0, estimateNode(s, family: family, components: spec.components))
                return max(leftH, rightH)
            }

            let gap: Double = family == .large ? 14 : (family == .small ? 6 : (layout == .chartCard ? 6 : 7))
            var parts: [Double] = []
            if let h = slots.header { parts.append(estimateNode(h, family: family, components: spec.components)) }
            if family == .medium && layout == .heroMetric {
                if let p = slots.primary, let s = slots.secondary {
                    var leftH = estimateNode(p, family: family, components: spec.components)
                    if let a = slots.actions { leftH += 6.0 + estimateNode(a, family: family, components: spec.components) }
                    parts.append(max(leftH, estimateNode(s, family: family, components: spec.components)))
                } else if let p = slots.primary, let a = slots.actions {
                    parts.append(max(
                        estimateNode(p, family: family, components: spec.components),
                        estimateNode(a, family: family, components: spec.components)
                    ))
                } else {
                    if let p = slots.primary { parts.append(estimateNode(p, family: family, components: spec.components)) }
                    if let a = slots.actions { parts.append(estimateNode(a, family: family, components: spec.components)) }
                }
                return parts.reduce(0, +) + Double(max(0, parts.count - 1)) * 6.0
            }
            if family == .medium, let p = slots.primary, let s = slots.secondary, layout != .checklistCard && layout != .chartCard {
                parts.append(max(
                    estimateNode(p, family: family, components: spec.components),
                    estimateNode(s, family: family, components: spec.components)
                ))
            } else if family == .medium && layout == .chartCard {
                if let p = slots.primary, let a = slots.actions {
                    parts.append(max(
                        estimateNode(p, family: family, components: spec.components),
                        estimateNode(a, family: family, components: spec.components)
                    ))
                } else if let p = slots.primary {
                    parts.append(estimateNode(p, family: family, components: spec.components))
                }
                if let s = slots.secondary { parts.append(estimateNode(s, family: family, components: spec.components)) }
                return parts.reduce(0, +) + Double(max(0, parts.count - 1)) * gap
            } else {
                if let p = slots.primary { parts.append(estimateNode(p, family: family, components: spec.components)) }
                if family != .small, let s = slots.secondary { parts.append(estimateNode(s, family: family, components: spec.components)) }
            }
            if let a = slots.actions { parts.append(estimateNode(a, family: family, components: spec.components)) }
            let showFooter: Bool = {
                guard let _ = slots.footer else { return false }
                if family == .small { return false }
                if family == .medium && (layout == .splitRing || layout == .chartCard || layout == .checklistCard) { return false }
                return true
            }()
            if showFooter, let f = slots.footer { parts.append(estimateNode(f, family: family, components: spec.components)) }
            return parts.reduce(0, +) + Double(max(0, parts.count - 1)) * gap
        }
        return estimateNode(spec.rootNode, family: family, components: spec.components)
    }

    public static func overflow(for spec: WidgetSpec, family: WidgetFamilySize) -> Double {
        let usesShell = spec.layout != nil && spec.layout != .custom && (spec.slots?.isEmpty == false)
        return max(
            0,
            estimatedContentHeight(of: spec, family: family)
                - maxContentHeight(for: family, usesShell: usesShell, preferredFamily: spec.preferredFamily)
        )
    }

    private static func estimateNode(
        _ node: WidgetNode,
        family: WidgetFamilySize,
        components: [String: WidgetNode],
        depth: Int = 0
    ) -> Double {
        guard depth <= 8 else { return 0 }
        let isShort = family.heightTier == .short
        switch node {
        case .component(let name):
            guard let def = components[name] else { return 0 }
            return estimateNode(def, family: family, components: components, depth: depth + 1)
        case .familyFilter(let families, let child):
            guard families.contains(family) else { return 0 }
            return estimateNode(child, family: family, components: components, depth: depth + 1)
        case .when(_, let show, let otherwise):
            return max(
                estimateNode(show, family: family, components: components, depth: depth + 1),
                otherwise.map { estimateNode($0, family: family, components: components, depth: depth + 1) } ?? 0
            )
        case .vStack(let spacing, _, let surfaceColor, let children):
            let gap = family == .small ? min(spacing ?? 8, 5) : (isShort ? min(spacing ?? 8, 6) : (spacing ?? 8))
            let visible = children.filter { if case .spacer = $0 { return false }; return true }
            let sum = visible.reduce(0.0) { $0 + estimateNode($1, family: family, components: components, depth: depth + 1) }
            let pad = surfaceColor == nil ? 0.0 : 14.0
            return sum + Double(max(0, visible.count - 1)) * gap + pad
        case .hStack(_, let surfaceColor, let children):
            let pad = surfaceColor == nil ? 0.0 : 14.0
            return (children.map { estimateNode($0, family: family, components: components, depth: depth + 1) }.max() ?? 0) + pad
        case .zStack(_, let surfaceColor, let children):
            let pad = surfaceColor == nil ? 0.0 : 14.0
            return (children.map { estimateNode($0, family: family, components: components, depth: depth + 1) }.max() ?? 0) + pad
        case .grid(let columns, let spacing, let children):
            let cols = max(1, columns)
            let rows = Int(ceil(Double(children.count) / Double(cols)))
            let maxChild = children.map { estimateNode($0, family: family, components: components, depth: depth + 1) }.max() ?? 28
            return Double(rows) * maxChild + Double(max(0, rows - 1)) * (spacing ?? 6)
        case .spacer:
            return 0
        case .divider:
            return 1
        case .text(_, let style, let maxLines, _, _):
            let lineH: Double
            switch style {
            case .metric:   lineH = family == .small ? 26 : 32
            case .headline: lineH = 20
            case .body:     lineH = 16
            case .caption:  lineH = 14
            case .kicker:   lineH = 13
            }
            let lines = family == .small ? 1 : min(2, maxLines ?? 1)
            return lineH * Double(lines)
        case .badge, .deltaBadge:
            return 22
        case .icon(_, let size, _, let chip):
            let pts = size ?? 15
            return chip ? pts + (family == .small ? 8 : 12) : pts
        case .progressBar(_, _, let label, _):
            return (label?.isEmpty == false) ? 26 : 8
        case .progressRing:
            return family == .small ? 48 : (family == .medium ? 60 : 68)
        case .barChart(_, let labelsKey, _, _, _, _):
            return isShort ? (labelsKey == nil ? 36 : 50) : (labelsKey == nil ? 78 : 96)
        case .sparkline(_, _, _, let height):
            return height ?? (family == .large ? 56 : 38)
        case .gauge(_, _, _, let label, _, let style, _):
            return style == .arc ? (family == .small ? 48 : 62) : (label?.isEmpty == false ? 28 : 10)
        case .activityRings(_, let size):
            return size ?? (family == .small ? 54 : 74)
        case .heatmap(_, let columns, _, _):
            if isShort { return 44 }
            let rows = 6.0
            let cellH = max(12.0, min(16.0, 96.0 / Double(max(3, columns))))
            return rows * cellH + max(0, rows - 1) * 5.0
        case .stackedBar(_, let height, let showLegend):
            return (height ?? 10) + ((showLegend && family != .small) ? (isShort ? 18 : 20) : 0)
        case .dotMatrix(let totalDots, _, _, _):
            return totalDots <= 8 ? 12 : Double(Int(ceil(Double(totalDots) / 7.0))) * 12
        case .weekStrip:
            return 44
        case .miniCalendar:
            switch family {
            case .small:  return 44
            case .medium: return 65 // compact 2-week strip (13 title + 12 header + 2*17 rows + 6 gaps)
            case .large:  return 132 // full 6-row-safe month grid
            }
        case .checklist:
            return family == .small ? 0 : (family == .large ? 140 : 46)
        case .bulletList:
            return family == .small ? 30 : 48
        case .scoreGrid:
            return 58
        case .actionButton(_, let style, _, _):
            if family == .small { return 28 }
            if style == .undoPill && isShort { return 28 }
            return style == .primary && family == .large ? 40 : 34
        case .toggleButton:
            return 36
        case .stepper:
            return 28
        case .quickAddRow:
            return isShort ? 30 : 32
        case .statePicker:
            return 30
        case .refreshButton:
            return 28
        case .relativeDate:
            return 22
        case .qrCode(_, _, let size, _):
            return size ?? (family == .small ? 72 : 92)
        case .mapSnapshot(_, _, _, _, _, _, let height, _):
            return height ?? (family == .small ? 72 : 96)
        case .image(_, _, _, let height, _, _, _, _):
            return height ?? 80
        }
    }

    private static func containsInteractiveButton(_ node: WidgetNode) -> Bool {
        switch node {
        case .actionButton, .toggleButton, .stepper, .quickAddRow, .statePicker, .refreshButton:
            return true
        case .vStack(_, _, _, let c), .hStack(_, _, let c), .zStack(_, _, let c), .grid(_, _, let c):
            return c.contains(where: containsInteractiveButton)
        case .familyFilter(_, let child):
            return containsInteractiveButton(child)
        case .when(_, let show, let otherwise):
            return containsInteractiveButton(show) || (otherwise.map(containsInteractiveButton) ?? false)
        default:
            return false
        }
    }
}
