import SwiftUI
import SharedKit

extension WidgetCustomizerSheet {
    @ViewBuilder
    func contentTab(_ w: StudioWidget) -> some View {
        let editableDecls = w.spec.state.filter {
            switch $0 {
            case .text, .number, .flag, .choice, .checklist, .date, .list: return true
            case .series: return false
            }
        }
        let editableSources = (w.spec.sources ?? []).filter { !($0.params ?? []).isEmpty }

        if editableDecls.isEmpty && editableSources.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "square.and.pencil").font(.system(size: 28)).foregroundStyle(.secondary)
                Text("No editable fields yet").font(.system(size: 16, weight: .semibold))
                Text("This widget uses dynamic or static values. Edit its structure anytime in Studio.")
                    .font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(24)
            .groupedCard()
        } else {
            if !editableSources.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Source Settings").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                    ForEach(Array(editableSources.enumerated()), id: \.offset) { _, src in
                        sourceParamsEditor(src, widget: w)
                    }
                }
                .padding(14)
                .groupedCard()
            }
            if !editableDecls.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(editableDecls, id: \.key) { decl in
                        declEditor(decl, widget: w)
                    }
                }
                .padding(14)
                .groupedCard()
            }
        }
    }

    @ViewBuilder
    private func sourceParamsEditor(_ src: WidgetSourceDecl, widget w: StudioWidget) -> some View {
        let params = src.params ?? []
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(params.enumerated()), id: \.offset) { pIdx, param in
                switch param.value {
                case .string(let currentStr):
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(humanizeKey(src.kind)) · \(humanizeKey(param.name))")
                            .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        TextField(
                            humanizeKey(param.name),
                            text: Binding(
                                get: { currentStr },
                                set: { next in
                                    var spec = w.spec
                                    if var sources = spec.sources,
                                       let sIdx = sources.firstIndex(where: { $0.id == src.id }),
                                       var pList = sources[sIdx].params,
                                       pList.indices.contains(pIdx) {
                                        pList[pIdx].value = .string(next)
                                        sources[sIdx].params = pList
                                        spec.sources = sources
                                        coordinator.updateSpec(spec, widgetId: w.id)
                                    }
                                }
                            )
                        )
                        .padding(.horizontal, 12).frame(minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.10)))
                    }
                case .bool(let currentBool):
                    Toggle(
                        "\(humanizeKey(src.kind)) · \(humanizeKey(param.name))",
                        isOn: Binding(
                            get: { currentBool },
                            set: { next in
                                var spec = w.spec
                                if var sources = spec.sources,
                                   let sIdx = sources.firstIndex(where: { $0.id == src.id }),
                                   var pList = sources[sIdx].params,
                                   pList.indices.contains(pIdx) {
                                    pList[pIdx].value = .bool(next)
                                    sources[sIdx].params = pList
                                    spec.sources = sources
                                    coordinator.updateSpec(spec, widgetId: w.id)
                                }
                            }
                        )
                    )
                    .font(.system(size: 14, weight: .medium))
                    .tint(Color(hex: 0x16A34A))
                case .number(let currentNum):
                    HStack {
                        Text("\(humanizeKey(src.kind)) · \(humanizeKey(param.name))").font(.system(size: 14, weight: .medium))
                        Spacer()
                        Text(WidgetRuntime.formatRuntimeNumber(currentNum)).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func declEditor(_ decl: WidgetStateDecl, widget w: StudioWidget) -> some View {
        let key = decl.key
        switch decl {
        case .text(_, let initial, _):
            let current: String = {
                if case .text(let s) = w.state.values[key] { return s }
                return initial
            }()
            VStack(alignment: .leading, spacing: 4) {
                Text(humanizeKey(key)).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                TextField(
                    humanizeKey(key),
                    text: Binding(
                        get: { current },
                        set: { val in
                            var st = w.state
                            st.values[key] = .text(val)
                            coordinator.updateState(st, widgetId: w.id)
                        }
                    )
                )
                .padding(.horizontal, 12).frame(minHeight: 40)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.10)))
            }

        case .number(_, let initial, let minVal, let maxVal, _):
            let current: Double = {
                if case .number(let n) = w.state.values[key] { return n }
                return initial
            }()
            HStack {
                Text(humanizeKey(key)).font(.system(size: 14, weight: .medium))
                Spacer()
                HStack(spacing: 8) {
                    Button {
                        var st = w.state
                        let next = current - 1
                        st.values[key] = .number(minVal.map { max($0, next) } ?? next)
                        coordinator.updateState(st, widgetId: w.id)
                    } label: {
                        Image(systemName: "minus").font(.system(size: 13, weight: .bold))
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.secondary.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                    Text(WidgetRuntime.formatRuntimeNumber(current))
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .frame(minWidth: 36)
                    Button {
                        var st = w.state
                        let next = current + 1
                        st.values[key] = .number(maxVal.map { min($0, next) } ?? next)
                        coordinator.updateState(st, widgetId: w.id)
                    } label: {
                        Image(systemName: "plus").font(.system(size: 13, weight: .bold))
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.secondary.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                }
            }

        case .flag(_, let initial, _):
            let current: Bool = {
                if case .flag(let b) = w.state.values[key] { return b }
                return initial
            }()
            Toggle(
                humanizeKey(key),
                isOn: Binding(
                    get: { current },
                    set: { val in
                        var st = w.state
                        st.values[key] = .flag(val)
                        coordinator.updateState(st, widgetId: w.id)
                    }
                )
            )
            .font(.system(size: 14, weight: .medium))
            .tint(Color(hex: 0x16A34A))

        case .choice(_, let options, let initial, _):
            let current: String = {
                if case .text(let s) = w.state.values[key] { return s }
                return initial
            }()
            VStack(alignment: .leading, spacing: 6) {
                Text(humanizeKey(key)).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                if options.count <= 4 {
                    SegmentedControl(
                        options: options.map { ($0, $0) },
                        selection: Binding(
                            get: { current },
                            set: { val in
                                var st = w.state
                                st.values[key] = .text(val)
                                coordinator.updateState(st, widgetId: w.id)
                            }
                        )
                    )
                } else {
                    Menu(current) {
                        ForEach(options, id: \.self) { opt in
                            Button(opt) {
                                var st = w.state
                                st.values[key] = .text(opt)
                                coordinator.updateState(st, widgetId: w.id)
                            }
                        }
                    }
                }
            }

        case .checklist(_, let initial, _):
            let items: [ChecklistEntry] = {
                if case .checklist(let list) = w.state.values[key] { return list }
                return initial
            }()
            VStack(alignment: .leading, spacing: 8) {
                Text(humanizeKey(key)).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    HStack(spacing: 8) {
                        Button {
                            var st = w.state
                            var list = items
                            list[idx].done.toggle()
                            st.values[key] = .checklist(list)
                            coordinator.updateState(st, widgetId: w.id)
                        } label: {
                            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(item.done ? Color(hex: 0x16A34A) : .secondary)
                                .font(.system(size: 18))
                        }
                        .buttonStyle(.plain)
                        TextField(
                            "Item",
                            text: Binding(
                                get: { item.label },
                                set: { val in
                                    var st = w.state
                                    var list = items
                                    list[idx].label = val
                                    st.values[key] = .checklist(list)
                                    coordinator.updateState(st, widgetId: w.id)
                                }
                            )
                        )
                        .padding(.horizontal, 10).frame(minHeight: 36)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
                        Button {
                            var st = w.state
                            var list = items
                            guard list.count > 1 else { return }
                            list.remove(at: idx)
                            st.values[key] = .checklist(list)
                            coordinator.updateState(st, widgetId: w.id)
                        } label: {
                            Image(systemName: "trash").font(.system(size: 13)).foregroundStyle(.secondary)
                                .frame(width: 30, height: 30)
                        }
                        .buttonStyle(.plain)
                    }
                }
                HStack(spacing: 8) {
                    TextField(
                        "Add item...",
                        text: Binding(
                            get: { newChecklistItemDraft[key] ?? "" },
                            set: { newChecklistItemDraft[key] = $0 }
                        )
                    )
                    .padding(.horizontal, 10).frame(minHeight: 36)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
                    Button("Add") {
                        let label = (newChecklistItemDraft[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !label.isEmpty else { return }
                        var st = w.state
                        var list = items
                        list.append(ChecklistEntry(label: String(label.prefix(40)), done: false))
                        st.values[key] = .checklist(list)
                        newChecklistItemDraft[key] = ""
                        coordinator.updateState(st, widgetId: w.id)
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 12).frame(minHeight: 36)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0x2563EB)))
                }
            }

        case .date(_, let initial, _):
            let currentISO: String? = {
                if case .text(let s) = w.state.values[key] { return s }
                return initial
            }()
            let currentDate = currentISO.flatMap(WidgetRuntime.parseISODate) ?? Date()
            HStack {
                Text(humanizeKey(key)).font(.system(size: 14, weight: .medium))
                Spacer()
                DatePicker(
                    "",
                    selection: Binding(
                        get: { currentDate },
                        set: { picked in
                            let f = DateFormatter()
                            f.locale = Locale(identifier: "en_US_POSIX")
                            f.dateFormat = "yyyy-MM-dd"
                            var st = w.state
                            st.values[key] = .text(f.string(from: picked))
                            coordinator.updateState(st, widgetId: w.id)
                        }
                    ),
                    displayedComponents: [.date]
                )
                .labelsHidden()
            }

        case .list(_, let initial, _):
            let items: [String] = {
                if case .list(let list) = w.state.values[key] { return list }
                return initial
            }()
            VStack(alignment: .leading, spacing: 8) {
                Text(humanizeKey(key)).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    HStack(spacing: 8) {
                        TextField(
                            "Item",
                            text: Binding(
                                get: { item },
                                set: { val in
                                    var st = w.state
                                    var list = items
                                    list[idx] = val
                                    st.values[key] = .list(list)
                                    coordinator.updateState(st, widgetId: w.id)
                                }
                            )
                        )
                        .padding(.horizontal, 10).frame(minHeight: 36)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
                        Button {
                            var st = w.state
                            var list = items
                            list.remove(at: idx)
                            st.values[key] = .list(list)
                            coordinator.updateState(st, widgetId: w.id)
                        } label: {
                            Image(systemName: "trash").font(.system(size: 13)).foregroundStyle(.secondary)
                                .frame(width: 30, height: 30)
                        }
                        .buttonStyle(.plain)
                    }
                }
                HStack(spacing: 8) {
                    TextField(
                        "Add item...",
                        text: Binding(
                            get: { newListItemDraft[key] ?? "" },
                            set: { newListItemDraft[key] = $0 }
                        )
                    )
                    .padding(.horizontal, 10).frame(minHeight: 36)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
                    Button("Add") {
                        let label = (newListItemDraft[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !label.isEmpty, items.count < 20 else { return }
                        var st = w.state
                        var list = items
                        list.append(String(label.prefix(120)))
                        st.values[key] = .list(list)
                        newListItemDraft[key] = ""
                        coordinator.updateState(st, widgetId: w.id)
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 12).frame(minHeight: 36)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0x2563EB)))
                }
            }

        default:
            EmptyView()
        }
    }
}
