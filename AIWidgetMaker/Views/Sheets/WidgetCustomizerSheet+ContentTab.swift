import SwiftUI
import SharedKit

extension WidgetCustomizerSheet {
    // MARK: - Tab 3: Content

    @ViewBuilder
    func contentTab(_ w: StudioWidget) -> some View {
        let stringKeys = w.snapshot.strings.keys.sorted()
        let numberKeys = w.snapshot.numbers.keys.sorted()
        let checklistKeys = w.snapshot.checklists.keys.sorted()

        if stringKeys.isEmpty && numberKeys.isEmpty && checklistKeys.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 28))
                    .foregroundStyle(.secondary)
                Text("No editable fields yet")
                    .font(.system(size: 16, weight: .semibold))
                Text("This widget uses dynamic or static text. Edit its structure anytime in Studio.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(24)
            .groupedCard()
        } else {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(stringKeys, id: \.self) { key in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(humanizeKey(key))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                        TextField(
                            humanizeKey(key),
                            text: Binding(
                                get: { w.snapshot.strings[key] ?? "" },
                                set: { val in
                                    var snap = w.snapshot
                                    snap.strings[key] = val
                                    coordinator.updateSnapshot(snap, widgetId: w.id)
                                }
                            )
                        )
                        .padding(.horizontal, 12).frame(minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.10)))
                    }
                }

                ForEach(numberKeys, id: \.self) { key in
                    let current = w.snapshot.numbers[key] ?? 0
                    HStack {
                        Text(humanizeKey(key))
                            .font(.system(size: 14, weight: .medium))
                        Spacer()
                        HStack(spacing: 8) {
                            Button {
                                var snap = w.snapshot
                                snap.numbers[key] = max(0, current - 1)
                                coordinator.updateSnapshot(snap, widgetId: w.id)
                            } label: {
                                Image(systemName: "minus")
                                    .font(.system(size: 13, weight: .bold))
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(Color.secondary.opacity(0.14)))
                            }
                            .buttonStyle(.plain)
                            Text(current.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(current)) : String(format: "%.1f", current))
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .frame(minWidth: 36)
                            Button {
                                var snap = w.snapshot
                                snap.numbers[key] = current + 1
                                coordinator.updateSnapshot(snap, widgetId: w.id)
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 13, weight: .bold))
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(Color.secondary.opacity(0.14)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                ForEach(checklistKeys, id: \.self) { key in
                    let items = w.snapshot.checklists[key] ?? []
                    VStack(alignment: .leading, spacing: 8) {
                        Text(humanizeKey(key))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                        ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                            HStack(spacing: 8) {
                                Button {
                                    var snap = w.snapshot
                                    guard var list = snap.checklists[key], idx < list.count else { return }
                                    list[idx].done.toggle()
                                    snap.checklists[key] = list
                                    coordinator.updateSnapshot(snap, widgetId: w.id)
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
                                            var snap = w.snapshot
                                            guard var list = snap.checklists[key], idx < list.count else { return }
                                            list[idx].label = val
                                            snap.checklists[key] = list
                                            coordinator.updateSnapshot(snap, widgetId: w.id)
                                        }
                                    )
                                )
                                .padding(.horizontal, 10).frame(minHeight: 36)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
                                Button {
                                    var snap = w.snapshot
                                    guard var list = snap.checklists[key], idx < list.count else { return }
                                    list.remove(at: idx)
                                    snap.checklists[key] = list
                                    coordinator.updateSnapshot(snap, widgetId: w.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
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
                                var snap = w.snapshot
                                var list = snap.checklists[key] ?? []
                                list.append(ChecklistEntry(label: label, done: false))
                                snap.checklists[key] = list
                                newChecklistItemDraft[key] = ""
                                coordinator.updateSnapshot(snap, widgetId: w.id)
                            }
                            .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 12).frame(minHeight: 36)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0x2563EB)))
                        }
                    }
                }
            }
            .padding(14)
            .groupedCard()
        }
    }
}
