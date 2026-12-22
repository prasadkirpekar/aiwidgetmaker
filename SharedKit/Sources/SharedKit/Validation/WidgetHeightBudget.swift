import Foundation

/// Single-source-of-truth height budget estimator aligned with `DeclarativeWidgetView`
/// and standard iPhone WidgetKit bounds (`158×158` S, `338×158` M, `338×345` L).
public enum WidgetHeightBudget {
    public static func maxContentHeight(for family: WidgetFamilySize) -> Double {
        let pad: Double = family.heightTier == .short ? 13 : 16
        return Double(family.referenceSize.height) - pad * 2
    }

    public static func estimatedContentHeight(of spec: WidgetSpec, family: WidgetFamilySize) -> Double {
        if let layout = spec.layout, layout != .custom, let slots = spec.slots, !slots.isEmpty {
            let gap: Double = family == .large ? 14 : (family == .small ? 6 : 8)
            var parts: [Double] = []
            if let h = slots.header { parts.append(estimateNode(h, family: family, components: spec.components)) }
            if family == .medium, let p = slots.primary, let s = slots.secondary, layout != .checklistCard {
                parts.append(max(
                    estimateNode(p, family: family, components: spec.components),
                    estimateNode(s, family: family, components: spec.components)
                ))
            } else {
                if let p = slots.primary { parts.append(estimateNode(p, family: family, components: spec.components)) }
                if family != .small, let s = slots.secondary { parts.append(estimateNode(s, family: family, components: spec.components)) }
            }
            if let a = slots.actions { parts.append(estimateNode(a, family: family, components: spec.components)) }
            if family != .small, let f = slots.footer { parts.append(estimateNode(f, family: family, components: spec.components)) }
            return parts.reduce(0, +) + Double(max(0, parts.count - 1)) * gap
        }
        return estimateNode(spec.rootNode, family: family, components: spec.components)
    }

    public static func overflow(for spec: WidgetSpec, family: WidgetFamilySize) -> Double {
        max(0, estimatedContentHeight(of: spec, family: family) - maxContentHeight(for: family))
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
            return family == .small ? 48 : 68
        case .barChart(_, let labelsKey, _, _, _, _):
            return isShort ? (labelsKey == nil ? 34 : 48) : (labelsKey == nil ? 46 : 64)
        case .sparkline(_, _, _, let height):
            return height ?? 34
        case .gauge(_, _, _, let label, _, let style, _):
            return style == .arc ? (family == .small ? 48 : 62) : (label?.isEmpty == false ? 28 : 10)
        case .activityRings(_, let size):
            return size ?? (family == .small ? 54 : 74)
        case .heatmap(_, let columns, _, _):
            return max(28, min(68, Double(max(3, columns)) * 8))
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
            return family == .small ? 30 : (style == .primary ? 40 : 34)
        case .toggleButton:
            return 36
        case .stepper:
            return 28
        case .quickAddRow:
            return 32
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
}
