import SwiftUI
import WidgetKit

extension DeclarativeWidgetView {
    @ViewBuilder
    func toggleButtonView(
        label: String,
        stateKey: String,
        onLabel: String?,
        offLabel: String?,
        onColor: ColorToken?,
        offColor: ColorToken?,
        icon: String?
    ) -> some View {
        let isOn = SnapshotMutator.isFlagOn(snapshot, flagKey: stateKey)
        let activeToken = isOn ? (onColor ?? spec.accentColor ?? .green) : (offColor ?? .muted)
        let bg = isOn ? resolveColor(activeToken) : colors.ink.opacity(0.12)
        let fg = isOn ? BrandSurface.contrastingInk(for: activeToken, isLightCanvas: isLightCanvas) : colors.ink
        let stateText = isOn ? (onLabel ?? "ON") : (offLabel ?? "OFF")
        let sym = icon ?? (isOn ? "checkmark.circle.fill" : "circle")

        actionContainer(action: .toggleFlag(flagKey: stateKey)) {
            HStack(spacing: 6) {
                Image(systemName: sym).font(.system(size: 13 * fontScale, weight: .semibold))
                Text(label).font(widgetFont(size: 12 * fontScale, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                Text(stateText)
                    .font(widgetFont(size: 11 * fontScale, weight: .bold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(Capsule().fill(isTinted ? colors.ink.opacity(isOn ? 0.25 : 0.10) : bg))
            .foregroundStyle(isTinted ? colors.ink : fg)
            .widgetAccentable(isTinted)
            .contentShape(Capsule())
        }
    }

    @ViewBuilder
    func stepperNodeView(
        counterKey: String,
        label: String?,
        step: Double,
        minValue: Double?,
        maxValue: Double?,
        unitLabel: String?,
        color: ColorToken?
    ) -> some View {
        let val = snapshot.numbers[counterKey] ?? minValue ?? 0
        let valStr = WidgetSnapshot.formatNumber(val) + (unitLabel.map { " \($0)" } ?? "")
        let token = color ?? spec.accentColor ?? .accent
        let tint = resolveColor(token)

        HStack(spacing: 8) {
            if let label, !label.isEmpty {
                Text(SnapshotInterpolator.resolve(label, snapshot: snapshot))
                    .font(widgetFont(size: 12 * fontScale, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
            }
            HStack(spacing: 6) {
                actionContainer(action: .incrementCounter(counterKey: counterKey, step: -abs(step), minValue: minValue, maxValue: maxValue, wrapToZero: false)) {
                    Image(systemName: "minus")
                        .font(widgetFont(size: 12, weight: .bold))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(colors.ink.opacity(0.14)))
                        .contentShape(Circle())
                }
                Text(valStr)
                    .font(widgetFont(size: 14 * fontScale, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: 32)
                actionContainer(action: .incrementCounter(counterKey: counterKey, step: abs(step), minValue: minValue, maxValue: maxValue, wrapToZero: false)) {
                    Image(systemName: "plus")
                        .font(widgetFont(size: 12, weight: .bold))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(isTinted ? colors.ink.opacity(0.25) : tint))
                        .foregroundStyle(isTinted ? colors.ink : BrandSurface.contrastingInk(for: token, isLightCanvas: isLightCanvas))
                        .contentShape(Circle())
                }
            }
        }
    }

    @ViewBuilder
    func quickAddRowView(counterKey: String, amounts: [Double], unitLabel: String?, maxValue: Double?, color: ColorToken?) -> some View {
        let token = color ?? spec.accentColor ?? .accent
        let bg = resolveSurface(token)
        let fg = resolveColor(token)
        HStack(spacing: 6) {
            ForEach(Array(amounts.prefix(4).enumerated()), id: \.offset) { _, amt in
                let prefix = amt > 0 ? "+" : ""
                let label = "\(prefix)\(WidgetSnapshot.formatNumber(amt))\(unitLabel ?? "")"
                actionContainer(action: .incrementCounter(counterKey: counterKey, step: amt, minValue: nil, maxValue: maxValue, wrapToZero: false)) {
                    Text(label)
                        .font(widgetFont(size: 12 * fontScale, weight: .bold))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: isShortHeight ? 30 : 32)
                        .background(Capsule().fill(isTinted ? colors.ink.opacity(0.16) : bg))
                        .foregroundStyle(isTinted ? colors.ink : fg)
                        .widgetAccentable(isTinted)
                        .contentShape(Capsule())
                }
            }
        }
    }

    @ViewBuilder
    func statePickerView(stateKey: String, options: [String], color: ColorToken?) -> some View {
        let current = snapshot.strings[stateKey] ?? options.first ?? ""
        let token = color ?? spec.accentColor ?? .accent
        let activeBg = resolveColor(token)
        let activeFg = BrandSurface.contrastingInk(for: token, isLightCanvas: isLightCanvas)

        let compactCyclePill = actionContainer(action: .cycleState(stateKey: stateKey, options: options)) {
            HStack(spacing: 6) {
                Circle()
                    .fill(isTinted ? colors.ink : resolveColor(token))
                    .frame(width: 6, height: 6)
                Text(current)
                    .font(widgetFont(size: 12 * fontScale, weight: .bold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(widgetFont(size: 10.5, weight: .bold))
                    .opacity(0.75)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 31)
            .background(Capsule().fill(isTinted ? colors.ink.opacity(0.20) : resolveSurface(token)))
            .overlay(Capsule().stroke(resolveColor(token).opacity(0.28), lineWidth: 0.8))
            .foregroundStyle(isTinted ? colors.ink : resolveColor(token))
            .contentShape(Capsule())
        }

        if family == .small || options.count > 4 {
            compactCyclePill
        } else {
            // Use ViewThatFits(in: .horizontal) so segmented pills render side-by-side ONLY when
            // every label fits 100% untruncated; in narrow bento columns it auto-switches to the sleek cycle pill!
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) {
                    ForEach(options, id: \.self) { opt in
                        let selected = opt == current
                        actionContainer(action: .setState(stateKey: stateKey, value: opt)) {
                            Text(opt)
                                .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 9)
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background(Capsule().fill(selected ? (isTinted ? colors.ink.opacity(0.28) : activeBg) : colors.ink.opacity(0.12)))
                                .foregroundStyle(selected ? (isTinted ? colors.ink : activeFg) : colors.ink)
                                .contentShape(Capsule())
                        }
                    }
                }
                compactCyclePill
            }
        }
    }

    @ViewBuilder
    func refreshButtonView(label: String?, color: ColorToken?) -> some View {
        let token = color ?? spec.accentColor
        let fg = resolveColor(token)
        let bg = token.map(resolveSurface) ?? colors.ink.opacity(0.12)
        actionContainer(action: .refreshData) {
            HStack(spacing: 4) {
                Image(systemName: "arrow.clockwise")
                    .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                if let label, !label.isEmpty {
                    Text(label)
                        .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, label?.isEmpty == false ? 9 : 7)
            .frame(minHeight: 28)
            .background(Capsule().fill(bg))
            .foregroundStyle(fg)
            .contentShape(Capsule())
        }
    }

    func scoreTile(_ tile: ScoreTileSpec, expands: Bool = false) -> some View {
        let value = snapshot.formattedNumber(for: tile.bindKey) ?? "0"
        let tileBg = tile.color.map(resolveSurface) ?? colors.ink.opacity(0.10)
        let tileBorder = tile.color.map { resolveColor($0).opacity(0.30) } ?? colors.ink.opacity(0.16)
        let metricColor = resolveColor(tile.color)
        return actionContainer(action: tile.action) {
            VStack(spacing: 3) {
                Text(value).font(widgetFont(size: (family == .large ? 38 : 30) * displayFontScale, weight: .heavy))
                    .monospacedDigit().minimumScaleFactor(0.65).lineLimit(1)
                    .foregroundStyle(metricColor)
                    .widgetAccentable(isTinted)
                Text(SnapshotInterpolator.resolve(tile.label, snapshot: snapshot))
                    .font(widgetFont(size: 12 * fontScale, weight: .semibold))
                    .opacity(0.82)
            }
            .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil)
            .padding(.vertical, expands ? 6 : 10)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tileBg))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tileBorder, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    @ViewBuilder
    func checklistNodeView(key: String, checkedColor: ColorToken?, spacious: Bool) -> some View {
        if family == .small {
            EmptyView()
        } else {
            let items = snapshot.checklist(for: key)
            let visibleItems = isShortHeight ? Array(items.prefix(4)) : Array(items.prefix(8))
            // Use 2 equal-width columns whenever >= 4 items so 4..8 items fit comfortably on Large
            // even alongside a countdown hero + circuit/trip bento card (0 bottom clipping!).
            let useSingleColumn = family == .large && visibleItems.count <= 3
            let colCount = useSingleColumn ? 1 : 2
            let gridGap: CGFloat = spacious ? 6 : 4
            let cols = Array(repeating: GridItem(.flexible(), spacing: gridGap, alignment: .leading), count: colCount)
            LazyVGrid(columns: cols, alignment: .leading, spacing: gridGap) {
                ForEach(Array(visibleItems.enumerated()), id: \.offset) { idx, item in
                    checklistPill(item, index: idx, key: key, checkedColor: checkedColor, spacious: spacious)
                }
            }
        }
    }

    @ViewBuilder
    func checklistPill(_ item: ChecklistEntry, index: Int, key: String, checkedColor: ColorToken?, spacious: Bool = false) -> some View {
        let action = WidgetAction.toggleChecklistItem(itemsKey: key, itemIndex: index)
        let accentToken = checkedColor ?? spec.accentColor
        let doneBg = accentToken.map(resolveSurface) ?? colors.ink.opacity(0.22)
        let doneIcon = accentToken.map { resolveColor($0) } ?? colors.ink
        let rowRadius: CGFloat = spacious ? 10 : 8
        let minH: CGFloat = family == .large ? 36 : (spacious ? 33 : 23)
        actionContainer(action: action) {
            HStack(spacing: 6) {
                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: spacious ? 13.5 : 11.5, weight: .semibold))
                    .foregroundStyle(item.done ? doneIcon : colors.ink.opacity(0.48))
                Text(item.label)
                    .font(widgetFont(size: (spacious ? 12.5 : 11.5) * fontScale, weight: item.done ? .medium : .semibold))
                    .lineLimit(1)
                    .strikethrough(item.done)
                    .opacity(item.done ? 0.78 : 1.0)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, spacious ? 10 : 8)
            .frame(maxWidth: .infinity, minHeight: minH, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: rowRadius, style: .continuous)
                    .fill(item.done ? doneBg : colors.ink.opacity(isLightCanvas ? 0.06 : 0.11))
            )
            .overlay(
                RoundedRectangle(cornerRadius: rowRadius, style: .continuous)
                    .stroke(item.done ? doneIcon.opacity(0.32) : colors.ink.opacity(isLightCanvas ? 0.07 : 0.10), lineWidth: 0.8)
            )
            .contentShape(RoundedRectangle(cornerRadius: rowRadius, style: .continuous))
        }
    }

    @ViewBuilder
    func actionButton(label: String, style: ButtonTone, color: ColorToken?, action: WidgetAction, fullWidth: Bool = false) -> some View {
        let minH: CGFloat = family == .small ? 30 : (style == .undoPill && isShortHeight ? 28 : (style == .primary && family == .large ? 40 : 33))
        let minW: CGFloat? = fullWidth ? nil : (style == .primary ? (family == .small ? 44 : 68) : nil)
        actionContainer(action: action) {
            Text(label)
                .font(widgetFont(size: isShortHeight && style == .undoPill ? 12 * fontScale : 13 * fontScale, weight: .bold))
                .lineLimit(1)
                .fixedSize(horizontal: !fullWidth, vertical: false)
                .padding(.horizontal, family == .small ? 10 : (style == .undoPill && isShortHeight ? 11 : 15))
                .frame(minWidth: minW, maxWidth: fullWidth ? .infinity : nil, minHeight: minH)
                .background(Capsule().fill(buttonBackground(style, color: color)))
                .foregroundStyle(buttonForeground(style, color: color))
                .widgetAccentable(isTinted)
                .contentShape(Capsule())
        }
    }

    func buttonBackground(_ style: ButtonTone, color: ColorToken?) -> Color {
        if let color, !isTinted {
            switch style {
            case .primary: return resolveColor(color)
            case .subtle, .undoPill: return resolveSurface(color)
            case .whitePill: return .white
            }
        }
        switch style {
        case .whitePill: return .white
        case .primary: return spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink
        case .subtle: return colors.ink.opacity(0.12)
        case .undoPill: return colors.ink.opacity(0.14)
        }
    }
    func buttonForeground(_ style: ButtonTone, color: ColorToken?) -> Color {
        if let color, !isTinted {
            switch style {
            case .primary: return BrandSurface.contrastingInk(for: color, isLightCanvas: isLightCanvas)
            case .subtle, .undoPill: return resolveColor(color)
            case .whitePill: return resolveColor(color)
            }
        }
        switch style {
        case .whitePill:
            return spec.surfaceTheme == .cobalt ? BrandSurface.cobalt : Color(hex: 0x0F172A)
        case .primary: return spec.surfaceTheme == .adaptive ? .white : colors.background
        default: return colors.ink
        }
    }

    /// In-app: plain Button. In WidgetKit: a real interactive AppIntent / deep Link.
    @ViewBuilder
    func actionContainer(action: WidgetAction, @ViewBuilder label: () -> some View) -> some View {
        if widgetKitMode {
            widgetButton(action: action, label: label)
        } else {
            Button { onAction(action) } label: { label() }
                .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    func widgetButton(action: WidgetAction, @ViewBuilder label: () -> some View) -> some View {
        switch action {
        case .incrementCounter(let key, let step, let minValue, let maxValue, let wrap):
            Button(intent: IncrementCounterIntent(widgetId: spec.id, counterKey: key, step: step, minValue: minValue, maxValue: maxValue, wrapToZero: wrap)) { label() }
                .buttonStyle(.plain)
        case .undoCounter(let history):
            Button(intent: UndoCounterIntent(widgetId: spec.id, historyKey: history)) { label() }
                .buttonStyle(.plain)
        case .toggleChecklistItem(let key, let index):
            Button(intent: ToggleChecklistItemIntent(widgetId: spec.id, itemsKey: key, itemIndex: index)) { label() }
                .buttonStyle(.plain)
        case .confirmableWrite(let actionId, let tool, _):
            Button(intent: ConfirmWriteActionIntent(widgetId: spec.id, actionId: actionId, mcpToolName: tool)) { label() }
                .buttonStyle(.plain)
        case .toggleFlag(let key):
            Button(intent: ToggleFlagIntent(widgetId: spec.id, flagKey: key)) { label() }
                .buttonStyle(.plain)
        case .cycleState(let key, let options):
            Button(intent: CycleStateIntent(widgetId: spec.id, stateKey: key, options: options)) { label() }
                .buttonStyle(.plain)
        case .setState(let key, let value):
            Button(intent: SetStateIntent(widgetId: spec.id, stateKey: key, value: value)) { label() }
                .buttonStyle(.plain)
        case .refreshData:
            Button(intent: RefreshWidgetDataIntent(widgetId: spec.id)) { label() }
                .buttonStyle(.plain)
        case .openURL(let template, _):
            if let url = URL(string: template) {
                Link(destination: url) { label() }
            } else { label() }
        case .openAskAI(let widgetId):
            if let url = URL(string: "aiwidgetmaker://ask?widgetId=\(widgetId)") {
                Link(destination: url) { label() }
            } else { label() }
        }
    }
}
