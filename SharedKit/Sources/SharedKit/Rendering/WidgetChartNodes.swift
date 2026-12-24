import SwiftUI
import WidgetKit

extension DeclarativeWidgetView {
    private func smoothSparklinePath(points: [CGPoint], closeToBottom bottomY: CGFloat? = nil) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        if let bottomY {
            path.move(to: CGPoint(x: first.x, y: bottomY))
            path.addLine(to: first)
        } else {
            path.move(to: first)
        }
        if points.count == 2, let second = points.last {
            path.addLine(to: second)
        } else if points.count > 2 {
            for i in 0..<(points.count - 1) {
                let p0 = points[i]
                let p1 = points[i + 1]
                let midX = (p0.x + p1.x) * 0.5
                path.addCurve(
                    to: p1,
                    control1: CGPoint(x: midX, y: p0.y),
                    control2: CGPoint(x: midX, y: p1.y)
                )
            }
        }
        if let bottomY, let last = points.last {
            path.addLine(to: CGPoint(x: last.x, y: bottomY))
            path.closeSubpath()
        }
        return path
    }

    @ViewBuilder
    func progressRingNodeView(valueKey: String, goalKey: String, unit: String, color: ColorToken?, explicitSize: CGFloat? = nil) -> some View {
        let value = snapshot.numbers[valueKey] ?? 0
        let goal = max(0.0001, snapshot.numbers[goalKey] ?? 1)
        let ratio = min(1, max(0, value / goal))
        let valLabel = snapshot.formattedNumber(for: valueKey) ?? "0"
        let goalLabel = snapshot.formattedNumber(for: goalKey) ?? "1"
        let strokeColor = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
        let ringSide: CGFloat = explicitSize ?? (family == .small ? 50 : (family == .medium ? 60 : 72))
        let lineW: CGFloat = ringSide >= 80 ? 8.0 : 6.5
        ZStack {
            Circle().stroke(colors.ink.opacity(isLightCanvas ? 0.12 : 0.16), lineWidth: lineW)
            Circle().trim(from: 0, to: ratio)
                .stroke(strokeColor, style: StrokeStyle(lineWidth: lineW, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .widgetAccentable(isTinted)
            VStack(spacing: 1) {
                Text("\(valLabel)/\(goalLabel)")
                    .font(widgetFont(size: (ringSide >= 80 ? 15 : 12.5) * fontScale, weight: .bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.45)
                    .lineLimit(1)
                if ringSide >= 80 && !unit.isEmpty && unit.count <= 8 {
                    Text(unit.uppercased())
                        .font(widgetFont(size: 8.5, weight: .bold))
                        .tracking(0.6)
                        .opacity(0.64)
                        .lineLimit(1)
                }
            }
            .padding(lineW + 3)
        }
        .frame(width: ringSide, height: ringSide)
        .accessibilityLabel("\(valLabel) of \(goalLabel) \(unit)")
    }

    @ViewBuilder
    func sparklineView(valuesKey: String, color: ColorToken?, filled: Bool, height: Double?) -> some View {
        let values = Array((snapshot.numberArrays[valuesKey] ?? []).suffix(32))
        let strokeColor = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
        let h = CGFloat(height ?? (family == .large ? 56 : 38))
        if values.count < 2 {
            EmptyView()
        } else {
            let minV = values.min() ?? 0
            let maxV = values.max() ?? 1
            let span = max(1e-6, maxV - minV)
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let insetX: CGFloat = 4
                let usableW = max(1, w - insetX * 2)
                let pts: [CGPoint] = values.enumerated().map { idx, val in
                    let x = insetX + usableW * CGFloat(idx) / CGFloat(max(1, values.count - 1))
                    let norm = CGFloat((val - minV) / span)
                    let y = (h - 10) * (1 - norm) + 5
                    return CGPoint(x: x, y: y)
                }
                ZStack {
                    if filled {
                        smoothSparklinePath(points: pts, closeToBottom: h)
                            .fill(LinearGradient(
                                colors: [strokeColor.opacity(0.32), strokeColor.opacity(0.0)],
                                startPoint: .top, endPoint: .bottom
                            ))
                    }
                    smoothSparklinePath(points: pts)
                        .stroke(strokeColor, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                        .widgetAccentable(isTinted)

                    if let last = pts.last {
                        Circle()
                            .fill(strokeColor.opacity(0.28))
                            .frame(width: 12, height: 12)
                            .position(last)
                        Circle()
                            .fill(strokeColor)
                            .frame(width: 5.5, height: 5.5)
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
        let rawSize = CGFloat(size ?? (family == .small ? 54 : 74))
        let outer: CGFloat = family == .small ? min(rawSize, 62) : (family == .medium ? min(rawSize, 84) : rawSize)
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
        let requestedCols = max(3, min(14, columns))
        let rawValues = snapshot.numberArrays[valuesKey] ?? snapshot.checklists[valuesKey]?.map { $0.done ? 1.0 : 0.0 } ?? []
        let values = Array(rawValues.suffix(requestedCols * 6))
        // On short (Medium/Small) cards, reflow 21..42-day grids (e.g. 28-day 7x4) into 14x2 or 14x3
        // so cells render as crisp GitHub-style squares instead of 7 skinny columns separated by 29pt gaps!
        let colCount = (isShortHeight && values.count >= 20 && requestedCols <= 7) ? 14 : requestedCols
        let rowCount = max(1, Int(ceil(Double(values.count) / Double(colCount))))
        let gap: CGFloat = isShortHeight ? 4 : 5
        let cellH: CGFloat = isShortHeight ? (rowCount <= 2 ? 18 : 13) : 16
        let totalH: CGFloat = CGFloat(rowCount) * cellH + CGFloat(max(0, rowCount - 1)) * gap
        let baseColor = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x16A34A) : colors.ink)
        let peak = max(1e-6, maxIntensity ?? values.max() ?? 1)
        if values.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: gap) {
                ForEach(0..<rowCount, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(0..<colCount, id: \.self) { col in
                            let idx = row * colCount + col
                            if idx < values.count {
                                let norm = max(0, min(1, values[idx] / peak))
                                let opacity: Double = norm <= 0 ? (isLightCanvas ? 0.10 : 0.13) : (norm < 0.25 ? 0.30 : (norm < 0.5 ? 0.54 : (norm < 0.75 ? 0.78 : 1.0)))
                                RoundedRectangle(cornerRadius: min(4.5, cellH * 0.26), style: .continuous)
                                    .fill(baseColor.opacity(opacity))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: cellH)
                                    .widgetAccentable(isTinted)
                            } else {
                                Color.clear
                                    .frame(maxWidth: .infinity)
                                    .frame(height: cellH)
                            }
                        }
                    }
                }
            }
            .frame(height: totalH)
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
