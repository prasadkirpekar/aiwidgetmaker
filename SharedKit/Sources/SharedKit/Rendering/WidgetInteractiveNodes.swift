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
        let isOn = flagValue(stateKey)
        let activeToken = isOn ? (onColor ?? style.accent ?? .green) : (offColor ?? .muted)
        let bg = isOn ? resolveColor(activeToken) : colors.ink.opacity(0.12)
        let fg = isOn ? BrandSurface.contrastingInk(for: activeToken, isLightCanvas: isLightCanvas) : colors.ink
        let stateText = isOn ? (onLabel ?? "ON") : (offLabel ?? "OFF")
        let sym = icon.map(IconRegistry.sfSymbol) ?? (isOn ? "checkmark.circle.fill" : "circle")

        actionContainer(action: .toggleFlag(key: stateKey)) {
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
        valueKey: String,
        label: String?,
        step: Double,
        unitLabel: String?,
        color: ColorToken?
    ) -> some View {
        let val = numberValue(valueKey) ?? 0
        let valStr = WidgetRuntime.formatRuntimeNumber(val) + (unitLabel.map { " \($0)" } ?? "")
        let token = color ?? style.accent ?? .accent
        let tint = resolveColor(token)

        HStack(spacing: 8) {
            if let label, !label.isEmpty {
                Text(resolveText(label))
                    .font(widgetFont(size: 12 * fontScale, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
            }
            HStack(spacing: 6) {
                actionContainer(action: .increment(key: valueKey, step: -abs(step), wrap: nil)) {
                    Image(systemName: "minus")
                        .font(widgetFont(size: 12, weight: .bold))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(colors.ink.opacity(0.14)))
                        .contentShape(Circle())
                }
                Text(valStr)
                    .font(widgetFont(size: 14 * fontScale, weight: .bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: 32)
                actionContainer(action: .increment(key: valueKey, step: abs(step), wrap: nil)) {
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
    func quickAddRowView(valueKey: String, amounts: [Double], unitLabel: String?, color: ColorToken?) -> some View {
        let token = color ?? style.accent ?? .accent
        let bg = resolveSurface(token)
        let fg = resolveColor(token)
        HStack(spacing: 6) {
            ForEach(Array(amounts.prefix(4).enumerated()), id: \.offset) { _, amt in
                let prefix = amt > 0 ? "+" : ""
                let label = "\(prefix)\(WidgetRuntime.formatRuntimeNumber(amt))\(unitLabel ?? "")"
                actionContainer(action: .increment(key: valueKey, step: amt, wrap: nil)) {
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
    func statePickerView(valueKey: String, color: ColorToken?) -> some View {
        let options = choiceOptions(valueKey)
        let current = stringValue(valueKey) ?? options.first ?? ""
        let token = color ?? style.accent ?? .accent
        let activeBg = resolveColor(token)
        let activeFg = BrandSurface.contrastingInk(for: token, isLightCanvas: isLightCanvas)

        let compactCyclePill = actionContainer(action: .cycle(key: valueKey)) {
            HStack(spacing: 6) {
                Circle().fill(isTinted ? colors.ink : resolveColor(token)).frame(width: 6, height: 6)
                Text(current).font(widgetFont(size: 12 * fontScale, weight: .bold)).lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down").font(widgetFont(size: 10.5, weight: .bold)).opacity(0.75)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 31)
            .background(Capsule().fill(isTinted ? colors.ink.opacity(0.20) : resolveSurface(token)))
            .overlay(Capsule().stroke(resolveColor(token).opacity(0.28), lineWidth: 0.8))
            .foregroundStyle(isTinted ? colors.ink : resolveColor(token))
            .contentShape(Capsule())
        }

        if family == .small || options.count > 4 || options.isEmpty {
            compactCyclePill
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) {
                    ForEach(options, id: \.self) { opt in
                        let selected = opt == current
                        actionContainer(action: .set(key: valueKey, value: .string(opt))) {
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

    func scoreTile(_ tile: ScoreTileSpec, expands: Bool = false) -> some View {
        let value = formattedKey(tile.value)
        let tileBg = tile.color.map(resolveSurface) ?? colors.ink.opacity(0.10)
        let tileBorder = tile.color.map { resolveColor($0).opacity(0.30) } ?? colors.ink.opacity(0.16)
        let metricColor = resolveColor(tile.color)
        return actionContainer(action: tile.action) {
            VStack(spacing: 3) {
                Text(value)
                    .font(widgetFont(size: (family == .large ? 38 : 30) * displayFontScale, weight: .heavy))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.65)
                    .lineLimit(1)
                    .foregroundStyle(metricColor)
                    .widgetAccentable(isTinted)
                Text(resolveText(tile.label))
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
            let items = checklistValue(key)
            if items.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(resolveColor(checkedColor ?? style.accent))
                    Text("All clear")
                        .font(widgetFont(size: 12 * fontScale, weight: .medium))
                        .opacity(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
            } else {
                let visibleItems = isShortHeight ? Array(items.prefix(4)) : Array(items.prefix(8))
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
    }

    @ViewBuilder
    func checklistPill(_ item: ChecklistEntry, index: Int, key: String, checkedColor: ColorToken?, spacious: Bool = false) -> some View {
        let action = WidgetAction.toggleItem(key: key, index: index)
        let accentToken = checkedColor ?? style.accent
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
    func actionButton(label: String, style tone: ButtonTone, color: ColorToken?, action: WidgetAction, fullWidth: Bool = false) -> some View {
        let minH: CGFloat = family == .small ? 30 : (tone == .undoPill && isShortHeight ? 28 : (tone == .primary && family == .large ? 40 : 33))
        let minW: CGFloat? = fullWidth ? nil : (tone == .primary ? (family == .small ? 44 : 68) : nil)
        actionContainer(action: action) {
            Text(label)
                .font(widgetFont(size: isShortHeight && tone == .undoPill ? 12 * fontScale : 13 * fontScale, weight: .bold))
                .lineLimit(1)
                .fixedSize(horizontal: !fullWidth, vertical: false)
                .padding(.horizontal, family == .small ? 10 : (tone == .undoPill && isShortHeight ? 11 : 15))
                .frame(minWidth: minW, maxWidth: fullWidth ? .infinity : nil, minHeight: minH)
                .background(Capsule().fill(buttonBackground(tone, color: color)))
                .foregroundStyle(buttonForeground(tone, color: color))
                .widgetAccentable(isTinted)
                .contentShape(Capsule())
        }
    }

    func buttonBackground(_ tone: ButtonTone, color: ColorToken?) -> Color {
        if let color, !isTinted {
            switch tone {
            case .primary: return resolveColor(color)
            case .subtle, .undoPill: return resolveSurface(color)
            case .whitePill: return .white
            }
        }
        switch tone {
        case .whitePill: return .white
        case .primary: return style.theme == .adaptive ? Color(hex: 0x2563EB) : colors.ink
        case .subtle: return colors.ink.opacity(0.12)
        case .undoPill: return colors.ink.opacity(0.14)
        }
    }

    func buttonForeground(_ tone: ButtonTone, color: ColorToken?) -> Color {
        if let color, !isTinted {
            switch tone {
            case .primary: return BrandSurface.contrastingInk(for: color, isLightCanvas: isLightCanvas)
            case .subtle, .undoPill, .whitePill: return resolveColor(color)
            }
        }
        switch tone {
        case .whitePill: return style.theme == .cobalt ? BrandSurface.cobalt : Color(hex: 0x0F172A)
        case .primary: return style.theme == .adaptive ? .white : colors.background
        default: return colors.ink
        }
    }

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
        case .increment(let key, let step, let wrap):
            Button(intent: IncrementCounterIntent(widgetId: spec.id, stateKey: key, step: step, wrap: wrap ?? false)) { label() }
                .buttonStyle(.plain)
        case .undo:
            Button(intent: UndoCounterIntent(widgetId: spec.id)) { label() }
                .buttonStyle(.plain)
        case .toggleItem(let key, let index):
            Button(intent: ToggleChecklistItemIntent(widgetId: spec.id, itemsKey: key, itemIndex: index)) { label() }
                .buttonStyle(.plain)
        case .confirmWrite(let source, let write, let args):
            let dict = Dictionary(uniqueKeysWithValues: (args ?? []).map { arg -> (String, Any) in
                switch arg.value {
                case .string(let s): return (arg.name, s)
                case .number(let n): return (arg.name, n)
                case .bool(let b): return (arg.name, b)
                }
            })
            let json = (try? JSONSerialization.data(withJSONObject: dict)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
            Button(intent: ConfirmWriteActionIntent(widgetId: spec.id, sourceId: source, writeTool: write, argumentsJSON: json)) { label() }
                .buttonStyle(.plain)
        case .toggleFlag(let key):
            Button(intent: ToggleFlagIntent(widgetId: spec.id, flagKey: key)) { label() }
                .buttonStyle(.plain)
        case .cycle(let key):
            Button(intent: CycleStateIntent(widgetId: spec.id, stateKey: key)) { label() }
                .buttonStyle(.plain)
        case .set(let key, let value):
            if case .string(let s) = value {
                Button(intent: SetStateIntent(widgetId: spec.id, stateKey: key, value: s)) { label() }
                    .buttonStyle(.plain)
            } else {
                Button(intent: RunWidgetActionIntent(widgetId: spec.id, action: action)) { label() }
                    .buttonStyle(.plain)
            }
        case .reset, .pushSeries, .batch:
            Button(intent: RunWidgetActionIntent(widgetId: spec.id, action: action)) { label() }
                .buttonStyle(.plain)
        case .refresh:
            Button(intent: RefreshWidgetDataIntent(widgetId: spec.id)) { label() }
                .buttonStyle(.plain)
        case .openURL(let urlTemplate):
            let resolved = resolveText(urlTemplate)
            if let url = URL(string: resolved), url.scheme?.lowercased() == "https" {
                Link(destination: url) { label() }
            } else { label() }
        case .askAI:
            if let url = URL(string: "aiwidgetmaker://ask?widgetId=\(spec.id)") {
                Link(destination: url) { label() }
            } else { label() }
        }
    }
}
