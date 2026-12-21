import SwiftUI
import SharedKit

extension WidgetCustomizerSheet {
    // MARK: - Tab 2: Style (Fonts 3x4 Grid, Larger Text, Pattern, Border)

    func styleTab(_ w: StudioWidget) -> some View {
        let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Font")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: cols, spacing: 8) {
                    ForEach(FontDesignToken.allCases, id: \.self) { tok in
                        let selected = (w.spec.fontDesign ?? .system) == tok
                        Button {
                            var s = w.spec
                            s.fontDesign = tok
                            coordinator.updateSpec(s, widgetId: w.id)
                        } label: {
                            VStack(spacing: 2) {
                                Text("Aa")
                                    .font(Self.chipFont(for: tok, size: 17))
                                Text(tok.displayName)
                                    .font(.system(size: 10, weight: .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(selected ? .white : .primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(selected ? Color(hex: 0x2563EB) : Color(uiColor: .secondarySystemGroupedBackground))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(selected ? Color.clear : Color.secondary.opacity(0.18), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Larger Text").font(.system(size: 15, weight: .medium))
                        Text("Boost metric readability").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { w.spec.typographyScale == .large },
                            set: { v in
                                var s = w.spec
                                s.typographyScale = v ? .large : .normal
                                coordinator.updateSpec(s, widgetId: w.id)
                            }
                        )
                    )
                    .labelsHidden()
                    .tint(Color(hex: 0x16A34A))
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Pattern")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    SegmentedControl(
                        options: BackgroundPatternToken.allCases.map { ($0, $0.displayName) },
                        selection: Binding(
                            get: { w.spec.backgroundPattern ?? .none },
                            set: { v in
                                var s = w.spec
                                s.backgroundPattern = v
                                coordinator.updateSpec(s, widgetId: w.id)
                            }
                        )
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Border")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    SegmentedControl(
                        options: WidgetBorderStyle.allCases.map { ($0, $0.displayName) },
                        selection: Binding(
                            get: { w.spec.borderStyle ?? .none },
                            set: { v in
                                var s = w.spec
                                s.borderStyle = v
                                coordinator.updateSpec(s, widgetId: w.id)
                            }
                        )
                    )
                }
            }
            .padding(14)
            .groupedCard()
        }
    }
}
