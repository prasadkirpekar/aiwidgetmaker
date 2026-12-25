import SwiftUI
import WidgetKit
import UIKit

public enum WidgetHeightTier: Sendable, Equatable {
    case short
    case tall
}

public extension WidgetFamilySize {
    var heightTier: WidgetHeightTier {
        self == .large ? .tall : .short
    }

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
    public var state: WidgetState
    public var surfaceMode: WidgetSurfaceMode = .default
    public var family: WidgetFamilySize = .medium
    public var widgetKitMode: Bool = false
    public var fillHeight: Bool = false
    public var cornerRadius: Double = 22
    public var onAction: (WidgetAction) -> Void = { _ in }

    let derived: [String: StateValue]
    let stateTypes: [String: String]
    let mergedScope: [String: StateValue]

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    public init(
        spec: WidgetSpec,
        state: WidgetState,
        surfaceMode: WidgetSurfaceMode = .default,
        family: WidgetFamilySize = .medium,
        widgetKitMode: Bool = false,
        fillHeight: Bool = false,
        cornerRadius: Double = 22,
        onAction: @escaping (WidgetAction) -> Void = { _ in }
    ) {
        self.spec = spec
        let reconciled = state.reconciled(with: spec)
        self.state = reconciled
        let evalNow = Date()
        let derivedMap = WidgetRuntime.evaluateDerived(spec: spec, values: reconciled.values, now: evalNow)
        self.derived = derivedMap
        self.stateTypes = spec.stateTypesMap
        var scope = reconciled.values
        for (k, v) in derivedMap { scope[k] = v }
        self.mergedScope = scope
        self.surfaceMode = surfaceMode
        self.family = family
        self.widgetKitMode = widgetKitMode
        self.fillHeight = fillHeight
        self.cornerRadius = cornerRadius
        self.onAction = onAction
    }

    // MARK: - Typed v2 State Accessors

    func resolveText(_ raw: String) -> String {
        WidgetRuntime.interpolate(raw, values: state.values, derived: derived, stateTypes: stateTypes)
    }

    func valueForKey(_ key: String) -> StateValue? {
        derived[key] ?? state.values[key]
    }

    func numberValue(_ key: String) -> Double? {
        guard let v = valueForKey(key) else { return nil }
        switch v {
        case .number(let n): return n.isFinite ? n : nil
        case .text(let s): return Double(s.trimmingCharacters(in: .whitespaces))
        case .flag(let b): return b ? 1 : 0
        default: return nil
        }
    }

    func stringValue(_ key: String) -> String? {
        guard let v = valueForKey(key) else { return nil }
        if case .text(let s) = v { return s }
        return WidgetRuntime.formatValueForDisplay(v, declaredType: stateTypes[key])
    }

    func flagValue(_ key: String) -> Bool {
        guard let v = valueForKey(key) else { return false }
        switch v {
        case .flag(let b): return b
        case .number(let n): return n != 0
        case .text(let s): return s.lowercased() == "true"
        default: return false
        }
    }

    func listValue(_ key: String) -> [String]? {
        guard let v = valueForKey(key) else { return nil }
        if case .list(let items) = v { return items }
        return nil
    }

    func seriesValue(_ key: String) -> [Double]? {
        guard let v = valueForKey(key) else { return nil }
        switch v {
        case .series(let nums): return nums
        case .checklist(let items): return items.map { $0.done ? 1.0 : 0.0 }
        default: return nil
        }
    }

    func checklistValue(_ key: String) -> [ChecklistEntry] {
        guard let v = valueForKey(key), case .checklist(let items) = v else { return [] }
        return items
    }

    func dateValue(_ key: String) -> Date? {
        guard let v = valueForKey(key), case .text(let s) = v else { return nil }
        return WidgetRuntime.parseISODate(s)
    }

    func choiceOptions(_ key: String) -> [String] {
        if case .choice(_, let options, _, _) = spec.stateDecl(for: key) {
            return options
        }
        return []
    }

    func formattedKey(_ key: String) -> String {
        WidgetRuntime.formatValueForDisplay(valueForKey(key), declaredType: stateTypes[key])
    }

    func resolveCoord(_ operand: CoordOperand) -> Double? {
        switch operand {
        case .literal(let d): return d
        case .ref(let key): return numberValue(key)
        }
    }

    func resolveNumOperand(_ operand: NumOperand) -> Double? {
        switch operand {
        case .literal(let d): return d.isFinite ? d : nil
        case .key(let key): return numberValue(key)
        }
    }

    // MARK: - Style & Surface Tokens

    var isShortHeight: Bool { family.heightTier == .short }
    var isTinted: Bool { surfaceMode == .tinted || renderingMode == .accented }
    var isDark: Bool { surfaceMode.resolvesDark(for: colorScheme) }
    var style: WidgetStyle { spec.style }

    var colors: (background: Color, ink: Color) {
        let base = BrandSurface.colors(theme: style.theme, dark: isDark, tinted: isTinted)
        if isTinted { return base }
        let bg = Self.parseHex(style.custom?.bg) ?? base.background
        let ink = Self.parseHex(style.custom?.ink) ?? base.ink
        return (bg, ink)
    }

    private var endBackgroundColor: Color {
        if let hex = Self.parseHex(style.custom?.bgEnd) { return hex }
        if let to = style.gradientTo {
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

    private var resolvedGradientPoints: (start: UnitPoint, end: UnitPoint) {
        if let deg = style.custom?.bgAngle {
            let rad = deg * .pi / 180.0
            let dx = sin(rad) * 0.5
            let dy = cos(rad) * 0.5
            return (
                UnitPoint(x: 0.5 - dx, y: 0.5 - dy),
                UnitPoint(x: 0.5 + dx, y: 0.5 + dy)
            )
        }
        switch style.gradientDirection ?? .diagonal {
        case .vertical: return (.top, .bottom)
        case .horizontal: return (.leading, .trailing)
        case .diagonal, .radial: return (.topLeading, .bottomTrailing)
        }
    }

    @ViewBuilder
    private var resolvedBackgroundView: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let dir = style.gradientDirection ?? .diagonal
        let stopColors = (style.custom?.bgStops ?? []).compactMap(Self.parseHex)
        let hasCustomEnd = style.custom?.bgEnd != nil || style.gradientTo != nil
        let hasCustomStart = style.custom?.bg != nil
        if isTinted {
            shape.fill(BrandSurface.backgroundGradient(theme: style.theme, gradientTo: style.gradientTo, dark: isDark, tinted: true))
        } else if stopColors.count >= 2 {
            let pts = resolvedGradientPoints
            shape.fill(LinearGradient(colors: stopColors, startPoint: pts.start, endPoint: pts.end))
        } else if !hasCustomStart && !hasCustomEnd {
            if dir == .radial {
                shape.fill(RadialGradient(colors: [colors.background.opacity(0.95), colors.background], center: .topLeading, startRadius: 10, endRadius: 240))
            } else {
                shape.fill(BrandSurface.backgroundGradient(theme: style.theme, gradientTo: style.gradientTo, dark: isDark, tinted: false))
            }
        } else {
            let start = colors.background
            let end = endBackgroundColor
            if dir == .radial && style.custom?.bgAngle == nil {
                shape.fill(RadialGradient(colors: [end, start], center: .topLeading, startRadius: 8, endRadius: 260))
            } else {
                let pts = resolvedGradientPoints
                shape.fill(LinearGradient(colors: [start, end], startPoint: pts.start, endPoint: pts.end))
            }
        }
    }

    @ViewBuilder
    private var patternOverlay: some View {
        if !isTinted, let pattern = style.pattern, pattern != .none {
            Canvas { ctx, size in
                let tint = colors.ink.opacity(0.08)
                switch pattern {
                case .none: break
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
        let accent = resolveColor(style.accent ?? .accent)
        switch style.border ?? .none {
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
        guard let hex = (style.custom?.bgStops?.first ?? style.custom?.bg)?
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
        return BrandSurface.isLightCanvas(theme: style.theme, dark: isDark)
    }

    var effectiveDark: Bool { !isLightCanvas }
    var fontScale: Double { style.typeScale == .large ? 1.08 : 1.0 }
    var displayFontScale: Double { style.typeScale == .large ? 1.24 : 1.0 }

    func safeToken(_ token: ColorToken) -> ColorToken {
        if isTinted || style.custom?.bg != nil { return token }
        switch style.theme {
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

    var effectiveAccentToken: ColorToken? {
        if let hex = style.custom?.accent { return .hex(hex) }
        return style.accent
    }

    func resolveColor(_ token: ColorToken?, fallback: Color? = nil) -> Color {
        if isTinted { return colors.ink }
        guard let token else { return fallback ?? colors.ink }
        if case .hex(let raw) = token {
            return Self.parseHex(raw) ?? fallback ?? colors.ink
        }
        if token == .ink { return colors.ink }
        if token == .muted { return colors.ink.opacity(isLightCanvas ? 0.64 : 0.72) }
        if token == .accent {
            if let customHex = style.custom?.accent, let c = Self.parseHex(customHex) {
                return c
            }
            let resolvedAccent = safeToken(style.accent ?? .accent)
            if case .hex(let raw) = resolvedAccent {
                return Self.parseHex(raw) ?? colors.ink
            }
            if resolvedAccent == .ink { return colors.ink }
            return BrandSurface.tokenColor(resolvedAccent, on: style.theme, dark: effectiveDark, accent: effectiveAccentToken)
        }
        let safe = safeToken(token)
        if safe == .ink { return colors.ink }
        return BrandSurface.tokenColor(safe, on: style.theme, dark: effectiveDark, accent: effectiveAccentToken)
    }

    func resolveSurface(_ token: ColorToken) -> Color {
        if isTinted { return colors.ink.opacity(0.14) }
        if case .hex(let raw) = token, let c = Self.parseHex(raw) {
            return c.opacity(isLightCanvas ? 0.13 : 0.22)
        }
        let target = (token == .accent && effectiveAccentToken != nil && effectiveAccentToken != .accent) ? effectiveAccentToken! : token
        let safe = safeToken(target)
        if safe == .ink { return colors.ink.opacity(isLightCanvas ? 0.10 : 0.18) }
        return BrandSurface.tokenSurface(safe, on: style.theme, dark: effectiveDark, accent: effectiveAccentToken)
    }

    @ViewBuilder
    private var specularRimOverlay: some View {
        if !isTinted && (style.border == nil || style.border == .none) {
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
        let usesNamedShell = spec.layout.shell != .stack
        let padH: CGFloat = family == .small ? 14 : 16
        let padV: CGFloat = family == .small ? 14 : ((usesNamedShell || family == .large) ? 16 : (spec.family == .large ? 13.5 : 15))
        let expands = fillHeight || widgetKitMode
        let styledContent = VStack(alignment: .leading, spacing: 0) {
            if usesNamedShell {
                if expands {
                    ViewThatFits(in: .vertical) {
                        renderShell(spec.layout.shell, slots: spec.layout.slots, compact: false)
                        renderShell(spec.layout.shell, slots: spec.layout.slots, compact: true)
                    }
                } else {
                    renderShell(spec.layout.shell, slots: spec.layout.slots, compact: false)
                }
            } else {
                renderRootNode(spec.layout.slots.primary, expands: expands)
            }
            if let err = state.lastError, !err.isEmpty {
                Text(err)
                    .font(widgetFont(size: 11 * fontScale, weight: .regular))
                    .opacity(0.85)
                    .padding(.top, 6)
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
        if expands, case .vStack(let spacing, let align, let surface, let box, let children) = root.kind, surface == nil, !box.hasVisualBox, box.action == nil, children.count >= 2 {
            let hasExplicitSpacer = children.contains { if case .spacer = $0.kind { return true }; return false }
            let hasFlexibleBlock = children.contains {
                switch $0.kind {
                case .scoreGrid, .checklist, .miniCalendar: return true
                default: return false
                }
            }
            let rawSpacing = spacing ?? 8
            let clamped = family == .small ? min(rawSpacing, 5) : (isShortHeight ? min(rawSpacing, 7) : rawSpacing)
            VStack(alignment: horizontalAlignment(align), spacing: CGFloat(clamped)) {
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

    // MARK: - Layout Shells

    @ViewBuilder
    private func renderShell(_ shell: WidgetLayoutShell, slots: WidgetLayoutSlots, compact: Bool = false) -> some View {
        let gap: CGFloat = compact ? (family == .large ? 10 : 4) : (family == .large ? 14 : (family == .small ? 6 : 8))
        let expands = fillHeight || widgetKitMode
        switch shell {
        case .heroMetric:
            if family == .medium {
                VStack(alignment: .leading, spacing: compact ? 4 : 6) {
                    if let header = slots.header { render(header) }
                    if expands { Spacer(minLength: 0) }
                    if let secondary = slots.secondary {
                        HStack(alignment: .center, spacing: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                render(slots.primary)
                                if let actions = slots.actions {
                                    renderActionSlot(actions)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            render(secondary)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    } else if let actions = slots.actions {
                        HStack(alignment: .bottom, spacing: 12) {
                            render(slots.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            renderActionSlot(actions)
                        }
                    } else {
                        render(slots.primary)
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
                    render(slots.primary)
                    if family != .small, let secondary = slots.secondary { render(secondary) }
                    if expands { Spacer(minLength: 0) }
                    if let actions = slots.actions {
                        renderActionSlot(actions)
                    } else if let footer = slots.footer, (family == .large && !compact) || containsInteractiveButton(footer) {
                        renderActionSlot(footer)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)
            }

        case .splitRing:
            if family == .medium, let secondary = slots.secondary {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: compact ? 3 : 5) {
                        if let header = slots.header { render(header) }
                        if expands { Spacer(minLength: 2) }
                        render(slots.primary)
                        if let actions = slots.actions {
                            if expands { Spacer(minLength: 2) }
                            renderActionSlot(actions)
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
                    if let secondary = slots.secondary {
                        HStack(alignment: .center, spacing: family == .small ? 8 : 16) {
                            render(slots.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            renderSecondaryHero(secondary)
                        }
                    } else {
                        render(slots.primary)
                    }
                    if expands { Spacer(minLength: 0) }
                    if family == .large {
                        Rectangle().fill(colors.ink.opacity(0.12)).frame(height: 1)
                    }
                    if let actions = slots.actions { renderActionSlot(actions) }
                    if family == .large, !compact, let footer = slots.footer { render(footer) }
                }
                .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)
            }

        case .chartCard:
            VStack(alignment: .leading, spacing: compact ? 4 : (family == .medium ? 6 : gap)) {
                if let header = slots.header { render(header) }
                if family == .medium, let actions = slots.actions {
                    HStack(alignment: .center, spacing: 10) {
                        render(slots.primary)
                        Spacer(minLength: 4)
                        renderActionSlot(actions)
                    }
                } else if family == .medium, let footer = slots.footer, isCompactInlineNode(footer) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        render(slots.primary)
                        Spacer(minLength: 0)
                        render(footer)
                    }
                } else {
                    render(slots.primary)
                }
                if expands { Spacer(minLength: 2) }
                if let secondary = slots.secondary { render(secondary) }
                if family != .medium, let actions = slots.actions {
                    if expands { Spacer(minLength: 2) }
                    renderActionSlot(actions)
                }
                if family == .large, !compact, let footer = slots.footer { render(footer) }
            }
            .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)

        case .checklistCard:
            VStack(alignment: .leading, spacing: compact ? 5 : (family == .medium ? 7 : gap)) {
                if let header = slots.header { render(header) }
                if family != .small, let secondary = slots.secondary { render(secondary) }
                if expands && family == .medium { Spacer(minLength: 2) }
                renderChecklistSlot(slots.primary, spacious: true)
                if expands && family == .large { Spacer(minLength: 0) }
                if let actions = slots.actions { renderActionSlot(actions) }
                if family == .large, !compact, let footer = slots.footer { render(footer) }
            }
            .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)

        case .countdownHero:
            VStack(alignment: .leading, spacing: gap) {
                if let header = slots.header { render(header) }
                if family == .medium, let secondary = slots.secondary {
                    if expands { Spacer(minLength: 0) }
                    HStack(alignment: .center, spacing: 14) {
                        render(slots.primary)
                        Spacer(minLength: 0)
                        render(secondary)
                    }
                    if expands { Spacer(minLength: 0) }
                } else {
                    if family == .small && expands { Spacer(minLength: 0) }
                    render(slots.primary)
                    if family == .large {
                        Rectangle().fill(colors.ink.opacity(0.12)).frame(height: 1)
                    }
                    if family != .small, let secondary = slots.secondary {
                        renderChecklistSlot(secondary, spacious: true)
                    }
                    if expands { Spacer(minLength: 0) }
                }
                if let actions = slots.actions { renderActionSlot(actions) }
                if !compact, let footer = slots.footer, (family != .small || slots.actions == nil) {
                    render(footer)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil, alignment: .leading)

        case .stack:
            renderRootNode(slots.primary, expands: expands)
        }
    }

    @ViewBuilder
    private func renderSecondaryHero(_ node: WidgetNode) -> some View {
        switch node.kind {
        case .progressRing(let valueKey, let goal, let unit, let color):
            let heroSide: CGFloat = family == .small ? 52 : (family == .medium ? 82 : 92)
            progressRingNodeView(valueKey: valueKey, goal: goal, unit: unit ?? "", color: color, explicitSize: heroSide)
        case .activityRings(let rings, let size):
            let targetSize: Double = family == .medium ? max(size ?? 82, 82) : (size ?? (family == .small ? 54 : 88))
            activityRingsView(rings: rings, size: targetSize)
        default:
            render(node)
        }
    }

    @ViewBuilder
    private func renderActionSlot(_ node: WidgetNode) -> some View {
        if case .actionButton(let label, let tone, let color, let action) = node.kind {
            actionButton(
                label: resolveText(label),
                style: tone ?? .primary,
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
        if case .checklist(let key, let checkedColor) = node.kind {
            checklistNodeView(key: key, checkedColor: checkedColor, spacious: spacious)
        } else {
            render(node)
        }
    }

    // MARK: - Node Rendering (crash-safe)

    private func render(_ node: WidgetNode) -> AnyView {
        if let showIn = node.showIn, !showIn.contains(family) {
            return AnyView(EmptyView())
        }

        switch node.kind {
        case .vStack(let spacing, let align, let surface, let box, let children):
            let rawSpacing = spacing ?? 8
            let clamped = family == .small ? min(rawSpacing, 5) : (isShortHeight ? min(rawSpacing, 6) : rawSpacing)
            let baseSpacing = CGFloat(clamped)
            let resolvedSpacing = (style.typeScale == .large && family != .large) ? baseSpacing * 0.82 : baseSpacing
            let nonSpacerCount = children.filter { if case .spacer = $0.kind { return false }; return true }.count
            if isShortHeight && nonSpacerCount > 4 {
                let trimmed = Array(children.prefix(4))
                let fullStack = VStack(alignment: horizontalAlignment(align), spacing: resolvedSpacing) {
                    ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child) }
                }
                let compactStack = VStack(alignment: horizontalAlignment(align), spacing: max(3, resolvedSpacing - 2)) {
                    ForEach(Array(trimmed.enumerated()), id: \.offset) { _, child in render(child) }
                }
                return AnyView(
                    ViewThatFits(in: .vertical) {
                        applyContainerBox(fullStack, surfaceColor: surface, box: box)
                        applyContainerBox(compactStack, surfaceColor: surface, box: box)
                    }
                )
            }
            let stack = VStack(alignment: horizontalAlignment(align), spacing: resolvedSpacing) {
                ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child) }
            }
            return AnyView(applyContainerBox(stack, surfaceColor: surface, box: box))

        case .hStack(let spacing, let surface, let box, let children):
            let resolvedSpacing = family == .small ? min(CGFloat(spacing ?? 8), 5) : (isShortHeight ? min(CGFloat(spacing ?? 8), 6) : CGFloat(spacing ?? 8))
            let stack = HStack(spacing: resolvedSpacing) {
                ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child) }
            }
            return AnyView(applyContainerBox(stack, surfaceColor: surface, box: box))

        case .zStack(let align, let anchor, let surface, let box, let children):
            let stack = ZStack(alignment: zAlignment(align, anchor: anchor)) {
                ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child) }
            }
            return AnyView(applyContainerBox(stack, surfaceColor: surface, box: box))

        case .grid(let columns, let spacing, let box, let children):
            let cols = Array(repeating: GridItem(.flexible(), spacing: CGFloat(spacing ?? 8), alignment: .leading), count: max(1, min(4, columns)))
            let gridView = LazyVGrid(columns: cols, alignment: .leading, spacing: CGFloat(spacing ?? 8)) {
                ForEach(Array(children.enumerated()), id: \.offset) { _, child in render(child) }
            }
            return AnyView(applyContainerBox(gridView, surfaceColor: nil, box: box))

        case .spacer:
            return AnyView(Spacer(minLength: 4))

        case .divider(let color, let opacity):
            let divColor = color.map { resolveColor($0) } ?? colors.ink.opacity(0.18)
            return AnyView(Rectangle().fill(divColor).opacity(opacity ?? 1.0).frame(height: 1))

        case .shape(let kind, let width, let height, let cornerRadius, let fill, let fillEnd, let gradientDirection, let stroke, let strokeWidth, let opacity, let offsetX, let offsetY):
            return AnyView(shapeNodeView(
                kind: kind, width: width, height: height, cornerRadius: cornerRadius,
                fill: fill, fillEnd: fillEnd, gradientDirection: gradientDirection,
                stroke: stroke, strokeWidth: strokeWidth,
                opacity: opacity, offsetX: offsetX, offsetY: offsetY
            ))

        case .path(let d, let viewBox, let width, let height, let fill, let fillEnd, let gradientDirection, let stroke, let strokeWidth, let opacity, let offsetX, let offsetY):
            return AnyView(pathNodeView(
                d: d, viewBox: viewBox, width: width, height: height,
                fill: fill, fillEnd: fillEnd, gradientDirection: gradientDirection,
                stroke: stroke, strokeWidth: strokeWidth,
                opacity: opacity, offsetX: offsetX, offsetY: offsetY
            ))

        case .icon(let name, let size, let color, let chip, let opacity, let offsetX, let offsetY):
            let sf = IconRegistry.sfSymbol(for: name)
            let pts = (size ?? 16) * fontScale
            let fg = resolveColor(color ?? effectiveAccentToken, fallback: colors.ink)
            if chip == true {
                let chipSide = family == .small ? pts + 8 : pts + 12
                return AnyView(
                    Image(systemName: sf)
                        .font(widgetFont(size: pts, weight: .semibold))
                        .foregroundStyle(fg)
                        .frame(width: chipSide, height: chipSide)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(resolveSurface(color ?? effectiveAccentToken ?? .accent)))
                        .opacity(opacity ?? 1.0)
                        .offset(x: CGFloat(offsetX ?? 0), y: CGFloat(offsetY ?? 0))
                        .widgetAccentable(isTinted)
                )
            }
            return AnyView(
                Image(systemName: sf)
                    .font(widgetFont(size: pts, weight: .semibold))
                    .foregroundStyle(fg)
                    .opacity(opacity ?? 1.0)
                    .offset(x: CGFloat(offsetX ?? 0), y: CGFloat(offsetY ?? 0))
                    .widgetAccentable(isTinted)
            )

        case .image(let url, let width, let height, let cornerRadius, let fit, let circular, let fallbackIcon, let opacity):
            return AnyView(imageNodeView(
                url: url,
                width: width,
                height: height,
                cornerRadius: cornerRadius,
                fit: fit ?? .fill,
                circular: circular ?? false,
                fallbackIcon: fallbackIcon
            ).opacity(opacity ?? 1.0))

        case .qrCode(let content, let size, _):
            let resolved = resolveText(content)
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

        case .mapSnapshot(let lat, let lon, let label, let width, let height, let cornerRadius):
            return AnyView(mapSnapshotNodeView(
                lat: resolveCoord(lat),
                lon: resolveCoord(lon),
                label: label,
                width: width,
                height: height,
                cornerRadius: cornerRadius
            ))

        case .text(let content, let textStyle, let maxLines, let color, let overrides):
            return AnyView(textView(resolveText(content), style: textStyle, maxLines: maxLines, color: color, overrides: overrides))

        case .badge(let label, let color):
            return AnyView(badgeView(resolveText(label), color: color))

        case .deltaBadge(let value, let suffix, let posColor, let negColor):
            return AnyView(deltaBadgeView(valueKey: value, suffix: suffix, posColor: posColor, negColor: negColor))

        case .bulletList(let itemsKey, let fallback):
            if family == .small { return AnyView(EmptyView()) }
            let items = listValue(itemsKey) ?? fallback ?? []
            return AnyView(VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 7) {
                        Circle().fill(colors.ink.opacity(0.8)).frame(width: 5, height: 5).padding(.top, 6)
                        Text(resolveText(item))
                            .font(widgetFont(size: 13 * fontScale, weight: .regular))
                            .lineLimit(2)
                            .minimumScaleFactor(0.78)
                    }
                }
            })

        case .dotMatrix(let dots, let valueKey, let goal, let color):
            let completed = numberValue(valueKey) ?? 0
            let total = resolveNumOperand(goal) ?? Double(dots)
            let filled = total > 0 ? min(dots, max(0, Int(round(completed / total * Double(dots))))) : 0
            let dotColor = resolveColor(color ?? effectiveAccentToken, fallback: colors.ink)
            return AnyView(HStack(spacing: 4) {
                ForEach(0..<dots, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(i < filled ? dotColor : colors.ink.opacity(0.22))
                        .frame(height: 6)
                        .widgetAccentable(isTinted)
                }
            })

        case .progressBar(let valueKey, let goal, let label, let color):
            let value = numberValue(valueKey) ?? 0
            let goalVal = max(0.0001, resolveNumOperand(goal) ?? 1)
            let ratio = min(1, max(0, value / goalVal))
            let pct = Int(round(ratio * 100))
            let barColor = resolveColor(color ?? effectiveAccentToken, fallback: style.theme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
            return AnyView(VStack(alignment: .leading, spacing: 4) {
                if let label, !label.isEmpty {
                    HStack {
                        Text(resolveText(label))
                            .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                            .opacity(0.85)
                        Spacer(minLength: 4)
                        Text("\(pct)%")
                            .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .opacity(0.85)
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

        case .progressRing(let valueKey, let goal, let unit, let color):
            return AnyView(progressRingNodeView(valueKey: valueKey, goal: goal, unit: unit ?? "", color: color))

        case .activityRings(let rings, let size):
            return AnyView(activityRingsView(rings: rings, size: size))

        case .gauge(let valueKey, let minVal, let maxVal, let label, let unit, let gaugeStyle, let color):
            return AnyView(gaugeNodeView(valueKey: valueKey, minValue: minVal ?? 0, maxValue: maxVal, label: label, unitLabel: unit, style: gaugeStyle ?? .linear, color: color))

        case .barChart(let valuesKey, let labelsKey, let maxBars, let color, let highlightColor, let barColors):
            let limit = maxBars ?? 7
            let values = Array((seriesValue(valuesKey) ?? []).suffix(limit))
            let labels = labelsKey.flatMap { listValue($0) } ?? []
            let peak = max(1e-6, values.max() ?? 1)
            let baseColor = resolveColor(color ?? style.accent, fallback: style.theme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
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
                                if let barColors, barColors.indices.contains(idx) { return resolveColor(barColors[idx]) }
                                if isLast, let highlightColor { return resolveColor(highlightColor) }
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

        case .sparkline(let valuesKey, let color, let filled, let height):
            return AnyView(sparklineView(valuesKey: valuesKey, color: color, filled: filled ?? true, height: height))

        case .heatmap(let valuesKey, let columns, let color, let maxIntensity):
            return AnyView(heatmapView(valuesKey: valuesKey, columns: columns, color: color, maxIntensity: maxIntensity))

        case .stackedBar(let segments, let height, let legend):
            return AnyView(stackedBarView(segments: segments, height: height, showLegend: legend ?? false))

        case .weekStrip(let highlightedKey, let color):
            return AnyView(weekStripView(highlightedKey: highlightedKey, color: color))

        case .miniCalendar(let highlightedKey, let color):
            switch family {
            case .small: return AnyView(weekStripView(highlightedKey: highlightedKey, color: color))
            case .medium: return AnyView(twoWeekStripView(highlightedKey: highlightedKey, color: color))
            case .large: return AnyView(miniCalendarView(highlightedKey: highlightedKey, color: color))
            }

        case .relativeDate(let dateKey, let dateStyle, let fallback, let color):
            if let date = dateValue(dateKey) {
                let delta = date.timeIntervalSinceNow
                let resolvedStyle = dateStyle ?? .relative
                if abs(delta) >= 86_400 && (resolvedStyle == .timer || resolvedStyle == .relative) {
                    let days = Int(ceil(abs(delta) / 86_400.0))
                    let humanText = delta >= 0 ? (days == 1 ? "Tomorrow" : "\(days) days") : "\(days)d ago"
                    let displaySize: CGFloat = family == .large ? 32 : (family == .small ? 22 : 26)
                    return AnyView(
                        Text(humanText)
                            .font(widgetFont(size: displaySize * displayFontScale, weight: .heavy))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(resolveColor(color))
                            .widgetAccentable(isTinted)
                    )
                }
                let textStyle: Text.DateStyle = {
                    switch resolvedStyle {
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
            return AnyView(textView(resolveText(fallback ?? "—"), style: .headline, maxLines: 1, color: color))

        case .scoreGrid(let left, let right):
            let expands = fillHeight || widgetKitMode
            return AnyView(
                HStack(spacing: 10) { scoreTile(left, expands: expands); scoreTile(right, expands: expands) }
                    .frame(maxHeight: expands ? .infinity : nil)
            )

        case .checklist(let itemsKey, let checkedColor):
            return AnyView(checklistNodeView(key: itemsKey, checkedColor: checkedColor, spacious: family == .large))

        case .actionButton(let label, let tone, let color, let action):
            return AnyView(actionButton(label: resolveText(label), style: tone ?? .primary, color: color, action: action))

        case .toggleButton(let label, let valueKey, let onLabel, let offLabel, let onColor, let offColor, let icon):
            return AnyView(toggleButtonView(
                label: resolveText(label),
                stateKey: valueKey,
                onLabel: onLabel,
                offLabel: offLabel,
                onColor: onColor,
                offColor: offColor,
                icon: icon
            ))

        case .stepper(let valueKey, let label, let step, let unit, let color):
            return AnyView(stepperNodeView(
                valueKey: valueKey,
                label: label,
                step: step,
                unitLabel: unit,
                color: color
            ))

        case .quickAddRow(let valueKey, let amounts, let unit, let color):
            return AnyView(quickAddRowView(valueKey: valueKey, amounts: amounts, unitLabel: unit, color: color))

        case .statePicker(let valueKey, let color):
            return AnyView(statePickerView(valueKey: valueKey, color: color))

        case .when(let condition, let show, let otherwise):
            let matched = WidgetRuntime.evaluateExpr(condition, scope: mergedScope, now: Date()) == .flag(true)
            if matched { return render(show) }
            if let otherwise { return render(otherwise) }
            return AnyView(EmptyView())

        case .unknown:
            return AnyView(EmptyView())
        }
    }

    private func isCompactInlineNode(_ node: WidgetNode) -> Bool {
        switch node.kind {
        case .text, .badge, .deltaBadge, .relativeDate: return true
        default: return false
        }
    }

    private func containsInteractiveButton(_ node: WidgetNode) -> Bool {
        switch node.kind {
        case .actionButton, .toggleButton, .stepper, .quickAddRow, .statePicker: return true
        default: return node.children.contains(where: containsInteractiveButton)
        }
    }

    private func horizontalAlignment(_ align: StackAlign?) -> HorizontalAlignment {
        switch align {
        case .center: return .center
        case .trailing: return .trailing
        default: return .leading
        }
    }

    private func zAlignment(_ align: StackAlign?, anchor: ZStackAnchor?) -> Alignment {
        if let anchor {
            switch anchor {
            case .topLeading: return .topLeading
            case .top: return .top
            case .topTrailing: return .topTrailing
            case .leading: return .leading
            case .center: return .center
            case .trailing: return .trailing
            case .bottomLeading: return .bottomLeading
            case .bottom: return .bottom
            case .bottomTrailing: return .bottomTrailing
            }
        }
        switch align {
        case .leading: return .leading
        case .trailing: return .trailing
        default: return .center
        }
    }
}

#Preview("Meeting — Medium") {
    let spec = SeedTemplates.canonical.first { $0.id == "w-meeting" }!
    DeclarativeWidgetView(spec: spec, state: SeedTemplates.canonicalState(for: spec))
        .padding()
}
#Preview("Launch — Large Dark") {
    let spec = SeedTemplates.canonical.first { $0.id == "w-launch" }!
    DeclarativeWidgetView(spec: spec, state: SeedTemplates.canonicalState(for: spec), surfaceMode: .dark, family: .large)
        .padding()
}
#Preview("Water — Small") {
    let spec = SeedTemplates.canonical.first { $0.id == "w-water" }!
    DeclarativeWidgetView(spec: spec, state: SeedTemplates.canonicalState(for: spec), family: .small)
        .padding()
}
