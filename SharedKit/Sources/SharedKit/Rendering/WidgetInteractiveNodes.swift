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
                        .frame(maxWidth: .infinity, minHeight: 32)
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

        if family == .small || options.count > 4 {
            actionContainer(action: .cycleState(stateKey: stateKey, options: options)) {
                HStack(spacing: 6) {
                    Text(current)
                        .font(widgetFont(size: 12 * fontScale, weight: .bold))
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(widgetFont(size: 11, weight: .semibold))
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 34)
                .background(Capsule().fill(isTinted ? colors.ink.opacity(0.20) : resolveSurface(token)))
                .foregroundStyle(isTinted ? colors.ink : resolveColor(token))
                .contentShape(Capsule())
            }
        } else {
            HStack(spacing: 5) {
                ForEach(options, id: \.self) { opt in
                    let selected = opt == current
                    actionContainer(action: .setState(stateKey: stateKey, value: opt)) {
                        Text(opt)
                            .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .background(Capsule().fill(selected ? (isTinted ? colors.ink.opacity(0.28) : activeBg) : colors.ink.opacity(0.12)))
                            .foregroundStyle(selected ? (isTinted ? colors.ink : activeFg) : colors.ink)
                            .contentShape(Capsule())
                    }
                }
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

    func scoreTile(_ tile: ScoreTileSpec) -> some View {
        let value = snapshot.formattedNumber(for: tile.bindKey) ?? "0"
        let tileBg = tile.color.map(resolveSurface) ?? colors.ink.opacity(0.10)
        let tileBorder = tile.color.map { resolveColor($0).opacity(0.32) } ?? colors.ink.opacity(0.16)
        let metricColor = resolveColor(tile.color)
        return actionContainer(action: tile.action) {
            VStack(spacing: 2) {
                Text(value).font(widgetFont(size: 30 * displayFontScale, weight: .heavy))
                    .monospacedDigit().minimumScaleFactor(0.65).lineLimit(1)
                    .foregroundStyle(metricColor)
                    .widgetAccentable(isTinted)
                Text(SnapshotInterpolator.resolve(tile.label, snapshot: snapshot))
                    .font(widgetFont(size: 12 * fontScale, weight: .medium))
                    .opacity(0.82)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 14).fill(tileBg))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(tileBorder, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    @ViewBuilder
    func checklistPill(_ item: ChecklistEntry, index: Int, key: String, checkedColor: ColorToken?) -> some View {
        let action = WidgetAction.toggleChecklistItem(itemsKey: key, itemIndex: index)
        let doneBg = checkedColor.map(resolveSurface) ?? colors.ink.opacity(0.28)
        let doneIcon = checkedColor.map { resolveColor($0) } ?? colors.ink
        actionContainer(action: action) {
            HStack(spacing: 5) {
                Text(item.done ? "✓" : "○")
                    .font(widgetFont(size: 12, weight: .bold))
                    .foregroundStyle(item.done ? doneIcon : colors.ink.opacity(0.8))
                Text(item.label).font(widgetFont(size: 12 * fontScale, weight: .medium)).lineLimit(1)
                    .strikethrough(item.done)
            }
            .padding(.horizontal, isShortHeight ? 8 : 10).padding(.vertical, isShortHeight ? 4 : 6)
            .background(Capsule().fill(item.done ? doneBg : colors.ink.opacity(0.14)))
            .overlay(Capsule().stroke(item.done && checkedColor != nil ? doneIcon.opacity(0.35) : Color.clear, lineWidth: 1))
            .contentShape(Capsule())
        }
    }

    @ViewBuilder
    func actionButton(label: String, style: ButtonTone, color: ColorToken?, action: WidgetAction) -> some View {
        actionContainer(action: action) {
            Text(label).font(widgetFont(size: 13 * fontScale, weight: .bold)).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, family == .small ? 8 : 13).frame(minHeight: family == .small ? 30 : (style == .primary ? 40 : 34))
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
