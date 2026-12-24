import SwiftUI
import WidgetKit
import UIKit

// LLD §4/§7.4 — Pure SwiftUI WidgetNode interpreter shared by App preview & WidgetKit.
// Interactive in the app via onAction closures; interactive in WidgetKit via real
// AppIntents (Increment / Undo / Toggle / ConfirmWrite) or deep Links.
public enum WidgetHeightTier: Sendable, Equatable {
    case short // systemSmall & systemMedium (~158pt tall on standard iPhones)
    case tall  // systemLarge (~345pt tall on standard iPhones)
}

public extension WidgetFamilySize {
    var heightTier: WidgetHeightTier {
        self == .large ? .tall : .short
    }

    /// Standard iPhone (390–393pt wide) WidgetKit point bounds so layouts that fit
    /// in preview also fit on non-Max iPhones (Pro Max gains extra breathing room).
    var referenceSize: CGSize {
        switch self {
        case .small:  return CGSize(width: 158, height: 158)
        case .medium: return CGSize(width: 338, height: 158)
        case .large:  return CGSize(width: 338, height: 345)
        }
    }
}

public struct DeclarativeWidgetView: View {
    public var spec: WidgetSpec
    public var snapshot: WidgetSnapshot
    public var surfaceMode: WidgetSurfaceMode = .default
    public var family: WidgetFamilySize = .medium
    public var widgetKitMode: Bool = false
    public var fillHeight: Bool = false
    public var cornerRadius: Double = 22
    public var onAction: (WidgetAction) -> Void = { _ in }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    public init(spec: WidgetSpec, snapshot: WidgetSnapshot, surfaceMode: WidgetSurfaceMode = .default,
                family: WidgetFamilySize = .medium, widgetKitMode: Bool = false, fillHeight: Bool = false,
                cornerRadius: Double = 22, onAction: @escaping (WidgetAction) -> Void = { _ in }) {
        self.spec = spec
        self.snapshot = spec.resolvedSnapshot(from: snapshot)
        self.surfaceMode = surfaceMode
        self.family = family; self.widgetKitMode = widgetKitMode; self.fillHeight = fillHeight
        self.cornerRadius = cornerRadius; self.onAction = onAction
    }

    var isShortHeight: Bool { family.heightTier == .short }
    var isTinted: Bool { surfaceMode == .tinted || renderingMode == .accented }
    var isDark: Bool { surfaceMode.resolvesDark(for: colorScheme) }
    var colors: (background: Color, ink: Color) {
        let base = BrandSurface.colors(theme: spec.surfaceTheme, dark: isDark, tinted: isTinted)
        if isTinted { return base }
        let bg = Self.parseHex(spec.customBgHex) ?? base.background
        let ink = Self.parseHex(spec.customInkHex) ?? base.ink
        return (bg, ink)
    }

    private var endBackgroundColor: Color {
        if let hex = Self.parseHex(spec.customBgEndHex) { return hex }
        if let to = spec.backgroundGradientTo {
            return BrandSurface.colors(theme: to, dark: isDark, tinted: isTinted).background
        }
        return colors.background
    }

    private static func parseHex(_ raw: String?) -> Color? {
        guard let raw else { return nil }
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard clean.count == 6, let val = UInt32(clean, radix: 16) else { return nil }
        let r = Double((val >> 16) & 0xFF) / 255.0
        let g = Double((val >> 8) & 0xFF) / 255.0
        let b = Double(val & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }

    @ViewBuilder
    private var resolvedBackgroundView: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let dir = spec.gradientDirection ?? .diagonal
        let hasCustomEnd = spec.customBgEndHex != nil || spec.backgroundGradientTo != nil
        let hasCustomStart = spec.customBgHex != nil
        if isTinted {
            shape.fill(BrandSurface.backgroundGradient(theme: spec.surfaceTheme, gradientTo: spec.backgroundGradientTo, dark: isDark, tinted: true))
        } else if !hasCustomStart && !hasCustomEnd {
            if dir == .radial {
                shape.fill(RadialGradient(colors: [colors.background.opacity(0.95), colors.background], center: .topLeading, startRadius: 10, endRadius: 240))
            } else {
                shape.fill(BrandSurface.backgroundGradient(theme: spec.surfaceTheme, gradientTo: spec.backgroundGradientTo, dark: isDark, tinted: false))
            }
        } else {
            let start = colors.background
            let end = endBackgroundColor
            switch dir {
            case .vertical:
                shape.fill(LinearGradient(colors: [start, end], startPoint: .top, endPoint: .bottom))
            case .horizontal:
                shape.fill(LinearGradient(colors: [start, end], startPoint: .leading, endPoint: .trailing))
            case .diagonal:
                shape.fill(LinearGradient(colors: [start, end], startPoint: .topLeading, endPoint: .bottomTrailing))
            case .radial:
                shape.fill(RadialGradient(colors: [end, start], center: .topLeading, startRadius: 8, endRadius: 260))
            }
        }
    }

    @ViewBuilder
    private var patternOverlay: some View {
        if !isTinted, let pattern = spec.backgroundPattern, pattern != .none {
            Canvas { ctx, size in
                let tint = colors.ink.opacity(0.08)
                switch pattern {
                case .none:
                    break
                case .dots:
                    let step: CGFloat = 14
                    for x in stride(from: 6.0, to: size.width, by: step) {
                        for y in stride(from: 6.0, to: size.height, by: step) {
                            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2.2, height: 2.2)), with: .color(tint))
                        }
                    }
                case .grid:
                    let step: CGFloat = 18
                    var path = Path()
                    for x in stride(from: 0.0, to: size.width, by: step) {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    for y in stride(from: 0.0, to: size.height, by: step) {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    ctx.stroke(path, with: .color(tint), lineWidth: 0.7)
                case .stripes:
                    let step: CGFloat = 14
                    var path = Path()
                    for x in stride(from: -size.height, to: size.width + size.height, by: step) {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                    }
                    ctx.stroke(path, with: .color(tint), lineWidth: 1.1)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var borderOverlay: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let accent = resolveColor(spec.accentColor ?? .accent)
        switch spec.borderStyle ?? .none {
        case .none:
            EmptyView()
        case .thin:
            shape.stroke(colors.ink.opacity(0.22), lineWidth: 1.2).allowsHitTesting(false)
        case .bold:
            shape.stroke(colors.ink.opacity(0.55), lineWidth: 3.0).allowsHitTesting(false)
        case .inset:
            RoundedRectangle(cornerRadius: max(8, cornerRadius - 5), style: .continuous)
                .stroke(colors.ink.opacity(0.28), lineWidth: 1.2)
                .padding(5)
                .allowsHitTesting(false)
        case .glow:
            shape.stroke(accent.opacity(0.75), lineWidth: 2.2)
                .shadow(color: accent.opacity(0.55), radius: 8)
                .allowsHitTesting(false)
        }
    }

    private var customBgIsLight: Bool? {
        guard let hex = spec.customBgHex?
            .trimmingCharacters(in: CharacterSet(charactersIn: "# "))
            .uppercased(),
              hex.count == 6,
              let value = UInt32(hex, radix: 16) else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return (0.299 * r + 0.587 * g + 0.114 * b) > 0.55
    }

    var isLightCanvas: Bool {
        if isTinted { return false }
        if let customBgIsLight { return customBgIsLight }
        return BrandSurface.isLightCanvas(theme: spec.surfaceTheme, dark: isDark)
    }

    var effectiveDark: Bool { !isLightCanvas }

    var fontScale: Double { spec.typographyScale == .large ? 1.08 : 1.0 }
    var displayFontScale: Double { spec.typographyScale == .large ? 1.24 : 1.0 }
    var resolvedFontDesign: Font.Design {
        switch spec.fontDesign ?? .system {
        case .rounded: return .rounded
        case .serif: return .serif
        case .monospaced: return .monospaced
        default: return .default
        }
    }

    func safeToken(_ token: ColorToken) -> ColorToken {
        if isTinted || spec.customBgHex != nil { return token }
        switch spec.surfaceTheme {
        case .amber:
            return [.amber, .orange, .yellow, .coral].contains(token) ? .ink : token
        case .emerald:
            return [.green, .teal, .cyan].contains(token) ? .mint : token
        case .teal:
            if token == .teal || token == .green { return .mint }
            return token == .cyan ? .ink : token
        case .sky:
            return [.blue, .cyan].contains(token) ? .ink : token
        case .cobalt:
            return [.blue, .indigo].contains(token) ? .cyan : token
        case .berry:
            return [.red, .pink, .coral].contains(token) ? .amber : token
        case .plum:
            return token == .purple ? .pink : token
        case .lime:
            if !effectiveDark && (token == .lime || token == .yellow) { return .green }
            return token
        default:
            return token
        }
    }

    func resolveColor(_ token: ColorToken?, fallback: Color? = nil) -> Color {
        if isTinted { return colors.ink }
        guard let token else {
            return fallback ?? colors.ink
        }
        if token == .ink { return colors.ink }
        if token == .muted { return colors.ink.opacity(isLightCanvas ? 0.64 : 0.72) }
        if token == .accent {
            let resolvedAccent = safeToken(spec.accentColor ?? .accent)
            if resolvedAccent == .ink { return colors.ink }
            return BrandSurface.tokenColor(resolvedAccent, on: spec.surfaceTheme, dark: effectiveDark, accent: spec.accentColor)
        }
        let safe = safeToken(token)
        if safe == .ink { return colors.ink }
        return BrandSurface.tokenColor(safe, on: spec.surfaceTheme, dark: effectiveDark, accent: spec.accentColor)
    }

    func resolveSurface(_ token: ColorToken) -> Color {
        if isTinted { return colors.ink.opacity(0.14) }
        let target = (token == .accent && spec.accentColor != nil && spec.accentColor != .accent)
            ? spec.accentColor!
            : token
        let safe = safeToken(target)
        if safe == .ink { return colors.ink.opacity(isLightCanvas ? 0.10 : 0.18) }
        return BrandSurface.tokenSurface(safe, on: spec.surfaceTheme, dark: effectiveDark, accent: spec.accentColor)
    }

    @ViewBuilder
    private var specularRimOverlay: some View {
        if !isTinted && (spec.borderStyle == nil || spec.borderStyle == WidgetBorderStyle.none) {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            colors.ink.opacity(effectiveDark ? 0.16 : 0.08),
                            colors.ink.opacity(effectiveDark ? 0.03 : 0.02),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
                .allowsHitTesting(false)
        }
    }

    public var body: some View {
        let usesShell = spec.layout != nil && spec.layout != .custom && (spec.slots?.isEmpty == false)
        let padH: CGFloat = family == .small ? 14 : 16
        let padV: CGFloat = family == .small ? 14 : ((usesShell || family == .large) ? 16 : (spec.preferredFamily == .large ? 13.5 : 15))
        let expands = fillHeight || widgetKitMode
        let styledContent = VStack(alignment: .leading, spacing: 0) {
            if usesShell, let layout = spec.layout, let slots = spec.slots {
                if expands {
                    ViewThatFits(in: .vertical) {
                        renderShell(layout, slots: slots, compact: false)
                        renderShell(layout, slots: slots, compact: true)
                    }
                } else {
                    renderShell(layout, slots: slots, compact: false)
                }
            } else {
                renderRootNode(spec.rootNode, expands: expands)
            }
            if let err = snapshot.lastError, err.contains("Paused") || err.contains("cached") || err.contains("Daily cap") {
                Text(err).font(widgetFont(size: 11 * fontScale, weight: .regular)).opacity(0.85).padding(.top, 6)
            }
        }
        .padding(.horizontal, padH)
        .padding(.vertical, padV)

        if expands {
            Color.clear
                .overlay(alignment: .topLeading) {
                    styledContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .background(resolvedBackgroundView)
                .overlay(patternOverlay)
                .overlay(specularRimOverlay)
                .overlay(borderOverlay)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .foregroundStyle(colors.ink)
        } else {
            styledContent
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(resolvedBackgroundView)
                .overlay(patternOverlay)
                .overlay(specularRimOverlay)
                .overlay(borderOverlay)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .foregroundStyle(colors.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func renderRootNode(_ root: WidgetNode, expands: Bool) -> some View {
        if expands, case .vStack(let spacing, let alignment, let surfaceColor, let children) = root, surfaceColor == nil, children.count >= 2 {
            let hasExplicitSpacer = children.contains { if case .spacer = $0 { return true }; return false }
            let hasFlexibleBlock = children.contains {
                switch $0 {
                case .scoreGrid, .checklist, .miniCalendar: return true
                default: return false
                }
            }
            let rawSpacing = spacing ?? 8
            let clamped = family == .small ? min(rawSpacing, 5) : (isShortHeight ? min(rawSpacing, 7) : rawSpacing)
            VStack(alignment: alignment == "center" ? .center : .leading, spacing: CGFloat(clamped)) {
                ForEach(Array(children.enumerated()), id: \.offset) { idx, child in
                    render(child)
                    if !hasExplicitSpacer && !hasFlexibleBlock && idx == 0 && children.count >= 2 {
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            render(root)
                .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .topLeading)
        }
    }

    // MARK: - Designer Layout Shells (Automatic S / M / L reflow)

    @ViewBuilder
    private func renderShell(_ layout: WidgetLayoutShell, slots: WidgetLayoutSlots, compact: Bool = false) -> some View {
        let gap: CGFloat = compact ? (family == .large ? 10 : 4) : (family == .large ? 14 : (family == .small ? 6 : 8))
        let expands = fillHeight || widgetKitMode
        switch layout {
        case .heroMetric:
            if family == .medium {
                VStack(alignment: .leading, spacing: compact ? 4 : 6) {
                    if let header = slots.header { render(header) }
                    if expands { Spacer(minLength: 0) }
                    if let primary = slots.primary, let secondary = slots.secondary {
                        HStack(alignment: .center, spacing: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                render(primary)
                                if let actions = slots.actions {
                                    renderActionSlot(actions, inSplitColumn: true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            render(secondary)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    } else if let primary = slots.primary, let actions = slots.actions {
                        HStack(alignment: .bottom, spacing: 12) {
                            render(primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            renderActionSlot(actions, inSplitColumn: false)
                        }
                    } else {
                        if let primary = slots.primary { render(primary) }
                        if let actions = slots.actions { renderActionSlot(actions, inSplitColumn: false) }
                    }
                    if !compact, slots.actions == nil, let footer = slots.footer {
                        if expands { Spacer(minLength: 0) }
                        render(footer)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: gap) {
                    if let header = slots.header { render(header) }
                    if expands { Spacer(minLength: 0) }
                    if let primary = slots.primary { render(primary) }
                    if family != .small, let secondary = slots.secondary { render(secondary) }
                    if expands { Spacer(minLength: 0) }
                    if let actions = slots.actions {
                        renderActionSlot(actions, inSplitColumn: false)
                    } else if let footer = slots.footer, (family == .large && !compact) || containsInteractiveButton(footer) {
                        renderActionSlot(footer, inSplitColumn: false)
                    } else if family == .large, !compact, let footer = slots.footer {
                        render(footer)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)
            }

        case .splitRing:
            let cleanedPrimary = strippedDuplicateProgressBar(slots.primary, secondary: slots.secondary)
            if family == .medium, let secondary = slots.secondary {
                // True 2-column Apple Fitness / Batteries asymmetric bento split:
                // Left column owns header + hero metric + bottom-docked actions;
                // Right column vertically centers a bold hero ring/gauge across full height.
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: compact ? 3 : 5) {
                        if let header = slots.header { render(header) }
                        if expands { Spacer(minLength: 2) }
                        if let primary = cleanedPrimary { render(primary) }
                        if let actions = slots.actions {
                            if expands { Spacer(minLength: 2) }
                            renderActionSlot(actions, inSplitColumn: true)
                        } else if !compact, let header = slots.header, !containsInteractiveButton(header), let footer = slots.footer {
                            if expands { Spacer(minLength: 2) }
                            render(footer)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)

                    renderSecondaryHero(secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)
            } else {
                let ringGap: CGFloat = family == .large ? (compact ? 10 : 14) : 6
                VStack(alignment: .leading, spacing: ringGap) {
                    if let header = slots.header { render(header) }
                    if expands { Spacer(minLength: 0) }
                    if let primary = cleanedPrimary, let secondary = slots.secondary {
                        HStack(alignment: .center, spacing: family == .small ? 8 : 16) {
                            render(primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            renderSecondaryHero(secondary)
                        }
                    } else if let primary = cleanedPrimary {
                        render(primary)
                    } else if let secondary = slots.secondary {
                        renderSecondaryHero(secondary)
                    }
                    if expands { Spacer(minLength: 0) }
                    if family == .large {
                        Rectangle().fill(colors.ink.opacity(0.12)).frame(height: 1)
                    }
                    if let actions = slots.actions { renderActionSlot(actions, inSplitColumn: false) }
                    if family == .large, !compact, let footer = slots.footer {
                        render(footer)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)
            }

        case .chartCard:
            VStack(alignment: .leading, spacing: compact ? 4 : (family == .medium ? 6 : gap)) {
                if let header = slots.header { render(header) }
                if family == .medium, let primary = slots.primary, let actions = slots.actions {
                    HStack(alignment: .center, spacing: 10) {
                        render(primary)
                        Spacer(minLength: 4)
                        renderActionSlot(actions, inSplitColumn: true)
                    }
                } else if family == .medium, let primary = slots.primary, let footer = slots.footer, isCompactInlineNode(footer) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        render(primary)
                        Spacer(minLength: 0)
                        render(footer)
                    }
                } else if let primary = slots.primary {
                    render(primary)
                }
                if expands { Spacer(minLength: 2) }
                if let secondary = slots.secondary { render(secondary) }
                if family != .medium, let actions = slots.actions {
                    if expands { Spacer(minLength: 2) }
                    renderActionSlot(actions, inSplitColumn: false)
                }
                if family == .large, !compact, let footer = slots.footer { render(footer) }
            }
            .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)

        case .checklistCard:
            let hasChecklist = slots.allNodes.contains { containsChecklist($0.node) }
            let cleanActions = strippedBogusChecklistAction(slots.actions, hasChecklist: hasChecklist)
            VStack(alignment: .leading, spacing: compact ? 5 : (family == .medium ? 7 : gap)) {
                if let header = slots.header { render(header) }
                if family != .small, let secondary = slots.secondary { render(secondary) }
                if expands && family == .medium { Spacer(minLength: 2) }
                if let primary = slots.primary { renderChecklistSlot(primary, spacious: true) }
                if expands && family == .large { Spacer(minLength: 0) }
                if let actions = cleanActions { renderActionSlot(actions, inSplitColumn: false) }
                if family == .large, !compact, let footer = slots.footer { render(footer) }
            }
            .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)

        case .countdownHero:
            let hasChecklist = slots.allNodes.contains { containsChecklist($0.node) }
            let cleanActions = strippedBogusChecklistAction(slots.actions, hasChecklist: hasChecklist)
            VStack(alignment: .leading, spacing: gap) {
                if let header = slots.header { render(header) }
                if family == .medium, let primary = slots.primary, let secondary = slots.secondary {
                    if expands { Spacer(minLength: 0) }
                    HStack(alignment: .center, spacing: 14) {
                        render(primary)
                        Spacer(minLength: 0)
                        render(secondary)
                    }
                    if expands { Spacer(minLength: 0) }
                } else {
                    if family == .small && expands { Spacer(minLength: 0) }
                    if let primary = slots.primary { render(primary) }
                    if family == .large {
                        Rectangle().fill(colors.ink.opacity(0.12)).frame(height: 1)
                    }
                    if family != .small, let secondary = slots.secondary {
                        renderChecklistSlot(secondary, spacious: true)
                    }
                    if expands { Spacer(minLength: 0) }
                }
                if let actions = cleanActions { renderActionSlot(actions, inSplitColumn: false) }
                if !compact, let footer = slots.footer {
                    if family != .small || cleanActions == nil {
                        render(footer)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)

        case .custom:
            renderRootNode(spec.rootNode, expands: expands)
        }
    }

    @ViewBuilder
    private func renderSecondaryHero(_ node: WidgetNode) -> some View {
        switch node {
        case .progressRing(let valueKey, let goalKey, let unit, let color):
            let heroSide: CGFloat = family == .small ? 52 : (family == .medium ? 82 : 92)
            progressRingNodeView(valueKey: valueKey, goalKey: goalKey, unit: unit, color: color, explicitSize: heroSide)
        case .activityRings(let rings, let size):
            let targetSize: Double = family == .medium ? max(size ?? 82, 82) : (size ?? (family == .small ? 54 : 88))
            activityRingsView(rings: rings, size: targetSize)
        default:
            render(node)
        }
    }

    @ViewBuilder
    private func renderActionSlot(_ node: WidgetNode, inSplitColumn: Bool) -> some View {
        if case .actionButton(let label, let style, let color, let action) = node {
            actionButton(
                label: SnapshotInterpolator.resolve(label, snapshot: snapshot),
                style: style,
                color: color,
                action: action,
                fullWidth: family == .small
            )
        } else {
            render(node)
        }
    }

    @ViewBuilder
    private func renderChecklistSlot(_ node: WidgetNode, spacious: Bool) -> some View {
        if case .checklist(let key, let checkedColor) = node {
            checklistNodeView(key: key, checkedColor: checkedColor, spacious: spacious)
        } else {
            render(node)
        }
    }

    private func strippedDuplicateProgressBar(_ primary: WidgetNode?, secondary: WidgetNode?) -> WidgetNode? {
        guard let primary, let secondary else { return primary }
        let ringKey: String? = {
            switch secondary {
            case .progressRing(let vk, _, _, _): return vk
            case .gauge(let vk, _, _, _, _, .arc, _): return vk
            default: return nil
            }
        }()
        guard let ringKey else { return primary }
        if case .progressBar(let pbKey, _, _, _) = primary, pbKey == ringKey {
            return nil
        }
        if case .vStack(let spacing, let alignment, let surface, let children) = primary {
            let filtered = children.filter { child in
                if case .progressBar(let pbKey, _, _, _) = child, pbKey == ringKey { return false }
                return true
            }
            return filtered.isEmpty ? nil : .vStack(spacing: spacing, alignment: alignment, surfaceColor: surface, children: filtered)
        }
        return primary
    }

    private func containsChecklist(_ node: WidgetNode) -> Bool {
        switch node {
        case .checklist: return true
        case .vStack(_, _, _, let c), .hStack(_, _, let c), .zStack(_, _, let c), .grid(_, _, let c):
            return c.contains(where: containsChecklist)
        case .familyFilter(_, let child): return containsChecklist(child)
        case .when(_, let show, let otherwise): return containsChecklist(show) || (otherwise.map(containsChecklist) ?? false)
        default: return false
        }
    }

    private func strippedBogusChecklistAction(_ actionNode: WidgetNode?, hasChecklist: Bool) -> WidgetNode? {
        guard hasChecklist, let actionNode else { return actionNode }
        if case .actionButton(_, _, _, .toggleChecklistItem) = actionNode {
            return nil
        }
        return actionNode
    }

    private func render(_ node: WidgetNode, componentStack: Set<String> = []) -> AnyView {
        switch node {
        case .vStack(let spacing, let alignment, let surfaceColor, let children):
            let rawSpacing = spacing ?? 8
            let clamped = family == .small ? min(rawSpacing, 5) : (isShortHeight ? min(rawSpacing, 6) : rawSpacing)
            let baseSpacing = CGFloat(clamped)
            let resolvedSpacing = (spec.typographyScale == .large && family != .large) ? baseSpacing * 0.82 : baseSpacing
            let nonSpacerCount = children.filter { if case .spacer = $0 { return false }; return true }.count
            if isShortHeight && nonSpacerCount > 4 {
                let trimmed = Array(children.prefix(4))
                let fullStack = VStack(alignment: alignment == "center" ? .center : .leading, spacing: resolvedSpacing) {
                    ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child, componentStack: componentStack) }
                }
                let compactStack = VStack(alignment: alignment == "center" ? .center : .leading, spacing: max(3, resolvedSpacing - 2)) {
                    ForEach(Array(trimmed.enumerated()), id: \.offset) { _, child in render(child, componentStack: componentStack) }
                }
                return AnyView(
                    ViewThatFits(in: .vertical) {
                        applyContainerSurface(fullStack, surfaceColor: surfaceColor)
                        applyContainerSurface(compactStack, surfaceColor: surfaceColor)
                    }
                )
            }
            let stack = VStack(alignment: alignment == "center" ? .center : .leading, spacing: resolvedSpacing) {
                ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child, componentStack: componentStack) }
            }
            return AnyView(applyContainerSurface(stack, surfaceColor: surfaceColor))
        case .hStack(let spacing, let surfaceColor, let children):
            let resolvedSpacing = family == .small ? min(CGFloat(spacing ?? 8), 5) : (isShortHeight ? min(CGFloat(spacing ?? 8), 6) : CGFloat(spacing ?? 8))
            let stack = HStack(spacing: resolvedSpacing) {
                ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child, componentStack: componentStack) }
            }
            return AnyView(applyContainerSurface(stack, surfaceColor: surfaceColor))
        case .zStack(let alignment, let surfaceColor, let children):
            let stack = ZStack(alignment: zAlignment(alignment)) {
                ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child, componentStack: componentStack) }
            }
            return AnyView(applyContainerSurface(stack, surfaceColor: surfaceColor))
        case .spacer:
            return AnyView(Spacer(minLength: 4))
        case .text(let content, let style, let maxLines, let bindKey, let color):
            // At true Small (2x2) size the water ring + button crowd out the
            // label column; the ring centre already shows "6/8".
            if family == .small && (bindKey == "cupsLabel" || bindKey == "goalSubtitle") {
                return AnyView(EmptyView())
            }
            var value: String = {
                if content.contains("{") {
                    let interpolated = SnapshotInterpolator.resolve(content, snapshot: snapshot)
                    if !interpolated.contains("{") { return interpolated }
                }
                if let key = bindKey, let bound = snapshot.strings[key] ?? snapshot.formattedNumber(for: key) {
                    return SnapshotInterpolator.resolve(bound, snapshot: snapshot)
                }
                return SnapshotInterpolator.resolve(content, snapshot: snapshot)
            }()
            // Small (2x2) has no room for "Pickleball · 67% won" next to Undo; show the metric only.
            if family == .small && value == "Water Tracker" { value = "Water" }
            if family == .small && bindKey == "winPctLabel", let sep = value.lastIndex(of: "·") {
                value = String(value[value.index(after: sep)...]).trimmingCharacters(in: .whitespaces)
            }
            return AnyView(textView(value, style: style, maxLines: maxLines, color: color))
        case .badge(let label, let color, let bindKey):
            let value: String = {
                if label.contains("{") {
                    let interpolated = SnapshotInterpolator.resolve(label, snapshot: snapshot)
                    if !interpolated.contains("{") { return interpolated }
                }
                if let key = bindKey {
                    if let boundStr = snapshot.strings[key] {
                        return SnapshotInterpolator.resolve(boundStr, snapshot: snapshot)
                    }
                    if label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                       let boundNum = snapshot.formattedNumber(for: key) {
                        return boundNum
                    }
                }
                return SnapshotInterpolator.resolve(label, snapshot: snapshot)
            }()
            return AnyView(badgeView(value, color: color))
        case .bulletList(let bindKey, let fallback):
            if family == .small { return AnyView(EmptyView()) }
            let items = snapshot.stringArrays[bindKey] ?? fallback
            return AnyView(VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 7) {
                        Circle().fill(colors.ink.opacity(0.8)).frame(width: 5, height: 5).padding(.top, 6)
                        Text(SnapshotInterpolator.resolve(item, snapshot: snapshot)).font(widgetFont(size: 13 * fontScale, weight: .regular)).lineLimit(2).minimumScaleFactor(0.78)
                    }
                }
            })
        case .dotMatrix(let totalDots, let completedKey, let totalKey, let color):
            if !spec.showProgress { return AnyView(EmptyView()) }
            let completed = snapshot.numbers[completedKey] ?? 0
            let total = snapshot.numbers[totalKey] ?? Double(totalDots)
            let filled = total > 0 ? min(totalDots, max(0, Int(round(completed / total * Double(totalDots))))) : 0
            let dotColor = resolveColor(color ?? spec.accentColor, fallback: colors.ink)
            return AnyView(HStack(spacing: 4) {
                ForEach(0..<totalDots, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(i < filled ? dotColor : colors.ink.opacity(0.22))
                        .frame(height: 6)
                        .widgetAccentable(isTinted)
                }
            })
        case .progressRing(let valueKey, let goalKey, let unit, let color):
            return AnyView(progressRingNodeView(valueKey: valueKey, goalKey: goalKey, unit: unit, color: color))
        case .scoreGrid(let left, let right):
            let expands = fillHeight || widgetKitMode
            return AnyView(
                HStack(spacing: 10) { scoreTile(left, expands: expands); scoreTile(right, expands: expands) }
                    .frame(maxHeight: expands ? .infinity : nil)
            )
        case .checklist(let key, let checkedColor):
            return AnyView(checklistNodeView(key: key, checkedColor: checkedColor, spacious: family == .large))
        case .actionButton(let label, let style, let color, let action):
            return AnyView(actionButton(label: SnapshotInterpolator.resolve(label, snapshot: snapshot), style: style, color: color, action: action))
        case .icon(let sfSymbol, let size, let color, let chip):
            let pts = (size ?? 16) * fontScale
            let fg = resolveColor(color ?? spec.accentColor, fallback: colors.ink)
            if chip {
                let chipSide = family == .small ? pts + 8 : pts + 12
                return AnyView(
                    Image(systemName: sfSymbol)
                        .font(widgetFont(size: pts, weight: .semibold))
                        .foregroundStyle(fg)
                        .frame(width: chipSide, height: chipSide)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(resolveSurface(color ?? spec.accentColor ?? .accent)))
                        .widgetAccentable(isTinted)
                )
            }
            return AnyView(
                Image(systemName: sfSymbol)
                    .font(widgetFont(size: pts, weight: .semibold))
                    .foregroundStyle(fg)
                    .widgetAccentable(isTinted)
            )
        case .divider:
            return AnyView(Rectangle().fill(colors.ink.opacity(0.18)).frame(height: 1))
        case .progressBar(let valueKey, let goalKey, let label, let color):
            if !spec.showProgress { return AnyView(EmptyView()) }
            let value = snapshot.numbers[valueKey] ?? 0
            let goal = max(0.0001, snapshot.numbers[goalKey] ?? 1)
            let ratio = min(1, max(0, value / goal))
            let pct = Int(round(ratio * 100))
            let barColor = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
            return AnyView(VStack(alignment: .leading, spacing: 4) {
                if let label, !label.isEmpty {
                    HStack {
                        Text(SnapshotInterpolator.resolve(label, snapshot: snapshot))
                            .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                            .opacity(0.85)
                        Spacer(minLength: 4)
                        Text("\(pct)%").font(widgetFont(size: 11 * fontScale, weight: .semibold)).monospacedDigit().opacity(0.85)
                    }
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(colors.ink.opacity(0.18))
                        Capsule()
                            .fill(barColor)
                            .frame(width: max(6, geo.size.width * ratio))
                            .widgetAccentable(isTinted)
                    }
                }
                .frame(height: 8)
            })
        case .barChart(let valuesKey, let labelsKey, let maxBars, let color, let highlightColor, let barColors):
            let limit = maxBars ?? 7
            let values = Array((snapshot.numberArrays[valuesKey] ?? []).suffix(limit))
            let labels = labelsKey.flatMap { snapshot.stringArrays[$0] } ?? []
            let peak = max(1e-6, values.max() ?? 1)
            let baseColor = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
            let barAreaH: CGFloat = isShortHeight ? 34 : 76
            let totalH: CGFloat = isShortHeight ? (labels.isEmpty ? 36 : 50) : (labels.isEmpty ? 78 : 96)
            return AnyView(Group {
                if values.isEmpty {
                    EmptyView()
                } else {
                    HStack(alignment: .bottom, spacing: family == .small ? 5 : 8) {
                        ForEach(Array(values.enumerated()), id: \.offset) { idx, val in
                            let hRatio = min(1, max(0.10, val / peak))
                            let isLast = idx == values.count - 1
                            let barFill: Color = {
                                if let barColors, barColors.indices.contains(idx) {
                                    return resolveColor(barColors[idx])
                                }
                                if isLast, let highlightColor {
                                    return resolveColor(highlightColor)
                                }
                                return baseColor.opacity(isLast ? 1.0 : 0.68)
                            }()
                            VStack(spacing: 4) {
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(colors.ink.opacity(isLightCanvas ? 0.07 : 0.11))
                                        .frame(maxWidth: family == .small ? 14 : 22)
                                        .frame(height: barAreaH)
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(barFill)
                                        .frame(maxWidth: family == .small ? 14 : 22)
                                        .frame(height: max(5, barAreaH * hRatio))
                                        .widgetAccentable(isTinted)
                                }
                                if labels.indices.contains(idx) {
                                    Text(labels[idx])
                                        .font(widgetFont(size: 10.5, weight: isLast ? .bold : .semibold))
                                        .lineLimit(1)
                                        .opacity(isLast ? 0.95 : 0.65)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: totalH)
                }
            })
        case .relativeDate(let timestampKey, let style, let fallbackText, let color):
            if let date = snapshot.timestamps[timestampKey] {
                let delta = date.timeIntervalSinceNow
                if abs(delta) >= 86_400 && (style == .timer || style == .relative) {
                    let days = Int(ceil(abs(delta) / 86_400.0))
                    let humanText = delta >= 0
                        ? (days == 1 ? "Tomorrow" : "\(days) days")
                        : "\(days)d ago"
                    let displaySize: CGFloat = family == .large ? 32 : (family == .small ? 22 : 26)
                    return AnyView(
                        Text(humanText)
                            .font(widgetFont(size: displaySize * displayFontScale, weight: .heavy))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(resolveColor(color))
                            .widgetAccentable(isTinted)
                    )
                }
                let textStyle: Text.DateStyle = {
                    switch style {
                    case .relative: return .relative
                    case .timer: return .timer
                    case .offset: return .offset
                    }
                }()
                return AnyView(
                    Text(date, style: textStyle)
                        .font(widgetFont(size: 22 * fontScale, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(resolveColor(color))
                        .widgetAccentable(isTinted)
                )
            }
            let fallback = SnapshotInterpolator.resolve(fallbackText ?? "", snapshot: snapshot)
            return AnyView(textView(fallback, style: .headline, maxLines: 1, color: color))
        case .familyFilter(let families, let child):
            if families.contains(family) {
                return render(child, componentStack: componentStack)
            }
            return AnyView(EmptyView())
        case .component(let name):
            guard !componentStack.contains(name), componentStack.count < 6,
                  let component = spec.components[name] else { return AnyView(EmptyView()) }
            return render(component, componentStack: componentStack.union([name]))
        case .when(let condition, let show, let otherwise):
            if condition.evaluate(in: snapshot) { return render(show, componentStack: componentStack) }
            if let otherwise { return render(otherwise, componentStack: componentStack) }
            return AnyView(EmptyView())
        case .grid(let columns, let spacing, let children):
            let cols = Array(repeating: GridItem(.flexible(), spacing: CGFloat(spacing ?? 8), alignment: .leading), count: max(1, min(4, columns)))
            return AnyView(LazyVGrid(columns: cols, alignment: .leading, spacing: CGFloat(spacing ?? 8)) {
                ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child, componentStack: componentStack) }
            })
        case .image(let urlBindKey, let url, let width, let height, let cornerRadius, let contentMode, let circular, let fallbackSymbol):
            return AnyView(imageNodeView(
                urlBindKey: urlBindKey, url: url, width: width, height: height,
                cornerRadius: cornerRadius, contentMode: contentMode, circular: circular, fallbackSymbol: fallbackSymbol
            ))
        case .qrCode(let content, let bindKey, let size, _):
            let raw = bindKey.flatMap { snapshot.strings[$0] } ?? content
            let resolved = SnapshotInterpolator.resolve(raw, snapshot: snapshot)
            let requested = CGFloat(size ?? (family == .small ? 66 : (family == .medium ? 78 : 96)))
            let boxSize = family == .small ? min(requested, 68) : (family == .medium ? min(requested, 78) : min(requested, 120))
            if let qr = WidgetMediaCache.generateQRCodeImage(from: resolved) {
                return AnyView(
                    Image(uiImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .padding(6)
                        .frame(width: boxSize, height: boxSize)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white))
                )
            }
            return AnyView(
                Image(systemName: "qrcode")
                    .font(widgetFont(size: boxSize * 0.55, weight: .regular))
                    .frame(width: boxSize, height: boxSize)
                    .foregroundStyle(colors.ink.opacity(0.6))
            )
        case .mapSnapshot(let latKey, let lonKey, let lat, let lon, let label, let width, let height, let cornerRadius):
            return AnyView(mapSnapshotNodeView(
                latKey: latKey, lonKey: lonKey, lat: lat, lon: lon,
                label: label, width: width, height: height, cornerRadius: cornerRadius
            ))
        case .sparkline(let valuesKey, let color, let filled, let height):
            return AnyView(sparklineView(valuesKey: valuesKey, color: color, filled: filled, height: height))
        case .gauge(let valueKey, let minValue, let maxValue, let label, let unit, let style, let color):
            return AnyView(gaugeNodeView(valueKey: valueKey, minValue: minValue, maxValue: maxValue, label: label, unitLabel: unit, style: style, color: color))
        case .activityRings(let rings, let size):
            return AnyView(activityRingsView(rings: rings, size: size))
        case .heatmap(let valuesKey, let columns, let color, let maxIntensity):
            return AnyView(heatmapView(valuesKey: valuesKey, columns: columns, color: color, maxIntensity: maxIntensity))
        case .stackedBar(let segments, let height, let showLegend):
            return AnyView(stackedBarView(segments: segments, height: height, showLegend: showLegend))
        case .deltaBadge(let valueKey, let suffix, let posColor, let negColor):
            return AnyView(deltaBadgeView(valueKey: valueKey, suffix: suffix, posColor: posColor, negColor: negColor))
        case .weekStrip(let highlightedKey, let color):
            return AnyView(weekStripView(highlightedKey: highlightedKey, color: color))
        case .miniCalendar(let highlightedKey, let color):
            switch family {
            case .small:
                return AnyView(weekStripView(highlightedKey: highlightedKey, color: color))
            case .medium:
                return AnyView(twoWeekStripView(highlightedKey: highlightedKey, color: color))
            case .large:
                return AnyView(miniCalendarView(highlightedKey: highlightedKey, color: color))
            }
        case .toggleButton(let label, let stateKey, let onLabel, let offLabel, let onColor, let offColor, let icon):
            return AnyView(toggleButtonView(
                label: SnapshotInterpolator.resolve(label, snapshot: snapshot),
                stateKey: stateKey, onLabel: onLabel, offLabel: offLabel, onColor: onColor, offColor: offColor, icon: icon
            ))
        case .stepper(let counterKey, let label, let step, let minV, let maxV, let unit, let color):
            return AnyView(stepperNodeView(
                counterKey: counterKey, label: label, step: step, minValue: minV, maxValue: maxV, unitLabel: unit, color: color
            ))
        case .quickAddRow(let counterKey, let amounts, let unit, let maxV, let color):
            return AnyView(quickAddRowView(counterKey: counterKey, amounts: amounts, unitLabel: unit, maxValue: maxV, color: color))
        case .statePicker(let stateKey, let options, let color):
            return AnyView(statePickerView(stateKey: stateKey, options: options, color: color))
        case .refreshButton(let label, let color):
            return AnyView(refreshButtonView(label: label, color: color))
        }
    }

    private func isCompactInlineNode(_ node: WidgetNode) -> Bool {
        switch node {
        case .text, .badge, .deltaBadge, .relativeDate:
            return true
        default:
            return false
        }
    }

    private func containsInteractiveButton(_ node: WidgetNode) -> Bool {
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

    private func zAlignment(_ raw: String?) -> Alignment {
        switch raw?.lowercased() {
        case "topleading": return .topLeading
        case "top": return .top
        case "toptrailing": return .topTrailing
        case "leading": return .leading
        case "trailing": return .trailing
        case "bottomleading": return .bottomLeading
        case "bottom": return .bottom
        case "bottomtrailing": return .bottomTrailing
        default: return .center
        }
    }

}

// MARK: - Canvas Previews
#Preview("Meeting — Medium") {
    let spec = SeedTemplates.canonical.first { $0.id == "w-meeting" }!
    DeclarativeWidgetView(spec: spec, snapshot: SeedTemplates.canonicalSnapshot(for: spec))
        .padding()
}
#Preview("Launch — Large Dark Surface") {
    let spec = SeedTemplates.canonical.first { $0.id == "w-launch" }!
    DeclarativeWidgetView(spec: spec, snapshot: SeedTemplates.canonicalSnapshot(for: spec), surfaceMode: .dark, family: .large)
        .padding()
}
#Preview("Pickleball — Tinted") {
    let spec = SeedTemplates.canonical.first { $0.id == "w-pickleball" }!
    DeclarativeWidgetView(spec: spec, snapshot: SeedTemplates.canonicalSnapshot(for: spec), surfaceMode: .tinted, family: .small)
        .padding()
}
#Preview("Water — Small") {
    let spec = SeedTemplates.canonical.first { $0.id == "w-water" }!
    DeclarativeWidgetView(spec: spec, snapshot: SeedTemplates.canonicalSnapshot(for: spec), family: .small)
        .padding()
}

