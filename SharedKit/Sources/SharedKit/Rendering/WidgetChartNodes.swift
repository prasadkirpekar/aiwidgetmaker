import SwiftUI
import WidgetKit

extension DeclarativeWidgetView {
    @ViewBuilder
    func sparklineView(valuesKey: String, color: ColorToken?, filled: Bool, height: Double?) -> some View {
        let values = Array((snapshot.numberArrays[valuesKey] ?? []).suffix(32))
        let strokeColor = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
        let h = CGFloat(height ?? 34)
        if values.count < 2 {
            EmptyView()
        } else {
            let minV = values.min() ?? 0
            let maxV = values.max() ?? 1
            let span = max(1e-6, maxV - minV)
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let pts: [CGPoint] = values.enumerated().map { idx, val in
                    let x = w * CGFloat(idx) / CGFloat(max(1, values.count - 1))
                    let norm = CGFloat((val - minV) / span)
                    let y = (h - 6) * (1 - norm) + 3
                    return CGPoint(x: x, y: y)
                }
                ZStack {
                    if filled, let first = pts.first, let last = pts.last {
                        Path { p in
                            p.move(to: CGPoint(x: first.x, y: h))
                            for pt in pts { p.addLine(to: pt) }
                            p.addLine(to: CGPoint(x: last.x, y: h))
                            p.closeSubpath()
                        }
                        .fill(LinearGradient(
                            colors: [strokeColor.opacity(0.32), strokeColor.opacity(0.02)],
                            startPoint: .top, endPoint: .bottom
                        ))
                    }
                    Path { p in
                        guard let first = pts.first else { return }
                        p.move(to: first)
                        for pt in pts.dropFirst() { p.addLine(to: pt) }
                    }
                    .stroke(strokeColor, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .widgetAccentable(isTinted)

                    if let last = pts.last {
                        Circle()
                            .fill(strokeColor)
                            .frame(width: 6, height: 6)
                            .position(last)
                            .widgetAccentable(isTinted)
                    }
                }
            }
            .frame(height: h)
        }
    }

    @ViewBuilder
    func gaugeNodeView(
        valueKey: String,
        minValue: Double,
        maxValue: Double,
        label: String?,
        unitLabel: String?,
        style: GaugeDisplayStyle,
        color: ColorToken?
    ) -> some View {
        let raw = snapshot.numbers[valueKey] ?? minValue
        let clamped = min(maxValue, max(minValue, raw))
        let valText = WidgetSnapshot.formatNumber(raw) + (unitLabel.map { " \($0)" } ?? "")
        let tint = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)

        if style == .arc {
            Gauge(value: clamped, in: minValue...maxValue) {
                Text(label ?? "")
                    .font(widgetFont(size: 11 * fontScale, weight: .medium))
            } currentValueLabel: {
                Text(WidgetSnapshot.formatNumber(raw))
                    .font(widgetFont(size: 14 * fontScale, weight: .bold))
                    .monospacedDigit()
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(tint)
            .widgetAccentable(isTinted)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                if let label, !label.isEmpty {
                    HStack {
                        Text(SnapshotInterpolator.resolve(label, snapshot: snapshot))
                            .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                            .opacity(0.85)
                        Spacer(minLength: 4)
                        Text(valText)
                            .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                            .monospacedDigit()
                            .opacity(0.85)
                    }
                }
                Gauge(value: clamped, in: minValue...maxValue) {
                    EmptyView()
                }
                .gaugeStyle(.accessoryLinearCapacity)
                .tint(tint)
                .widgetAccentable(isTinted)
            }
        }
    }

    @ViewBuilder
    func activityRingsView(rings: [ActivityRingSpec], size: Double?) -> some View {
        let outer = CGFloat(size ?? (family == .small ? 54 : 74))
        let lineWidth: CGFloat = family == .small ? 5.5 : 7
        let gap: CGFloat = 2.5
        ZStack {
            ForEach(Array(rings.prefix(3).enumerated()), id: \.offset) { idx, ring in
                let val = snapshot.numbers[ring.valueBindKey] ?? 0
                let goal = max(0.0001, snapshot.numbers[ring.goalBindKey] ?? 1)
                let ratio = min(1, max(0, val / goal))
                let ringColor = resolveColor(ring.color)
                let inset = CGFloat(idx) * (lineWidth + gap)
                let diameter = max(12, outer - inset * 2)
                ZStack {
                    Circle()
                        .stroke(ringColor.opacity(0.20), lineWidth: lineWidth)
                    Circle()
                        .trim(from: 0, to: ratio)
                        .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .widgetAccentable(isTinted)
                }
                .frame(width: diameter, height: diameter)
            }
        }
        .frame(width: outer, height: outer)
    }

    @ViewBuilder
    func heatmapView(valuesKey: String, columns: Int, color: ColorToken?, maxIntensity: Double?) -> some View {
        let colCount = max(3, min(14, columns))
        let values = Array((snapshot.numberArrays[valuesKey] ?? []).suffix(colCount * 6))
        let baseColor = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x16A34A) : colors.ink)
        let peak = max(1e-6, maxIntensity ?? values.max() ?? 1)
        if values.isEmpty {
            EmptyView()
        } else {
            let gridCols = Array(repeating: GridItem(.flexible(), spacing: 3), count: colCount)
            LazyVGrid(columns: gridCols, spacing: 3) {
                ForEach(Array(values.enumerated()), id: \.offset) { _, v in
                    let norm = max(0, min(1, v / peak))
                    let opacity: Double = norm <= 0 ? 0.10 : (norm < 0.25 ? 0.28 : (norm < 0.5 ? 0.52 : (norm < 0.75 ? 0.76 : 1.0)))
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(baseColor.opacity(opacity))
                        .aspectRatio(1, contentMode: .fit)
                        .widgetAccentable(isTinted)
                }
            }
        }
    }

    @ViewBuilder
    func stackedBarView(segments: [StackedBarSegmentSpec], height: Double?, showLegend: Bool) -> some View {
        let vals = segments.map { max(0, snapshot.numbers[$0.valueBindKey] ?? 0) }
        let total = vals.reduce(0, +)
        let barHeight = CGFloat(height ?? 10)
        VStack(alignment: .leading, spacing: isShortHeight ? 4 : 6) {
            GeometryReader { geo in
                let usable = max(1, geo.size.width - CGFloat(max(0, segments.count - 1)) * 2)
                HStack(spacing: 2) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { idx, seg in
                        let frac = total > 0 ? vals[idx] / total : (1.0 / Double(max(1, segments.count)))
                        Rectangle()
                            .fill(resolveColor(seg.color))
                            .frame(width: max(4, usable * CGFloat(frac)))
                            .widgetAccentable(isTinted)
                    }
                }
                .clipShape(Capsule())
            }
            .frame(height: barHeight)

            if showLegend && family != .small {
                HStack(spacing: 10) {
                    ForEach(Array(segments.prefix(4).enumerated()), id: \.offset) { idx, seg in
                        HStack(spacing: 4) {
                            Circle().fill(resolveColor(seg.color)).frame(width: 6, height: 6)
                            Text("\(seg.label) \(WidgetSnapshot.formatNumber(vals[idx]))")
                                .font(widgetFont(size: 11 * fontScale, weight: .medium))
                                .lineLimit(1)
                                .opacity(0.85)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    func deltaBadgeView(valueKey: String, suffix: String?, posColor: ColorToken?, negColor: ColorToken?) -> some View {
        let num = snapshot.numbers[valueKey] ?? snapshot.strings[valueKey].flatMap(Double.init) ?? 0
        let arrow = num > 0 ? "↑" : (num < 0 ? "↓" : "→")
        let sign = num > 0 ? "+" : ""
        let text = "\(arrow) \(sign)\(WidgetSnapshot.formatNumber(num))\(suffix ?? "")"
        let token: ColorToken = num > 0 ? (posColor ?? .green) : (num < 0 ? (negColor ?? .red) : .muted)
        badgeView(text, color: token)
    }
}
