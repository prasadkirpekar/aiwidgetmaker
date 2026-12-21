import SwiftUI
import SharedKit

extension WidgetCustomizerSheet {
    // MARK: - Tab 1: Theme (Presets + Colors + Gradient + Accent + Text Color)

    func themeTab(_ w: StudioWidget) -> some View {
        let isGradient = w.spec.customBgEndHex != nil || w.spec.backgroundGradientTo != nil

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Presets")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(stylePresets) { preset in
                            Button {
                                var s = w.spec
                                s.customBgHex = preset.bg
                                s.customBgEndHex = preset.end
                                s.customInkHex = preset.ink
                                s.fontDesign = preset.font
                                s.borderStyle = preset.border
                                s.backgroundPattern = preset.pattern
                                s.gradientDirection = preset.dir
                                coordinator.updateSpec(s, widgetId: w.id)
                            } label: {
                                VStack(spacing: 3) {
                                    Text("Aa")
                                        .font(Self.chipFont(for: preset.font, size: 17))
                                        .foregroundStyle(Self.colorFromHex(preset.ink) ?? .white)
                                    Text(preset.name)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle((Self.colorFromHex(preset.ink) ?? .white).opacity(0.9))
                                }
                                .frame(width: 72, height: 52)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    Self.colorFromHex(preset.bg) ?? .blue,
                                                    Self.colorFromHex(preset.end ?? preset.bg) ?? .blue,
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.horizontal, -20)
            }

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Background")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        ColorPicker(
                            "",
                            selection: Binding(
                                get: { Self.colorFromHex(w.spec.customBgHex) ?? BrandSurface.colors(theme: w.spec.surfaceTheme, dark: false, tinted: false).background },
                                set: { c in
                                    var s = w.spec
                                    s.customBgHex = Self.hexString(from: c)
                                    coordinator.updateSpec(s, widgetId: w.id)
                                }
                            ),
                            supportsOpacity: false
                        )
                        .labelsHidden()
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(WidgetSurfaceTheme.allCases, id: \.self) { theme in
                                let c = BrandSurface.colors(theme: theme, dark: false, tinted: false).background
                                let selected = w.spec.customBgHex == nil && w.spec.surfaceTheme == theme
                                Button {
                                    var s = w.spec
                                    s.surfaceTheme = theme
                                    s.customBgHex = nil
                                    s.customInkHex = nil
                                    coordinator.updateSpec(s, widgetId: w.id)
                                } label: {
                                    Circle().fill(c)
                                        .frame(width: 28, height: 28)
                                        .overlay(Circle().stroke(selected ? Color(hex: 0x2563EB) : Color.secondary.opacity(0.3), lineWidth: selected ? 2.5 : 1))
                                        .padding(2)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(theme.rawValue)
                            }
                        }
                    }
                }

                SegmentedControl(
                    options: [(false, "Solid"), (true, "Gradient")],
                    selection: Binding(
                        get: { isGradient },
                        set: { enable in
                            var s = w.spec
                            if enable {
                                if s.customBgEndHex == nil && s.backgroundGradientTo == nil {
                                    s.backgroundGradientTo = .plum
                                }
                            } else {
                                s.customBgEndHex = nil
                                s.backgroundGradientTo = nil
                            }
                            coordinator.updateSpec(s, widgetId: w.id)
                        }
                    )
                )

                if isGradient {
                    HStack(spacing: 10) {
                        Text("End Color")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                        ColorPicker(
                            "",
                            selection: Binding(
                                get: {
                                    Self.colorFromHex(w.spec.customBgEndHex)
                                        ?? BrandSurface.colors(theme: w.spec.backgroundGradientTo ?? w.spec.surfaceTheme, dark: false, tinted: false).background
                                },
                                set: { c in
                                    var s = w.spec
                                    s.customBgEndHex = Self.hexString(from: c)
                                    coordinator.updateSpec(s, widgetId: w.id)
                                }
                            ),
                            supportsOpacity: false
                        )
                        .labelsHidden()
                        Spacer()
                        HStack(spacing: 4) {
                            ForEach(GradientDirectionToken.allCases, id: \.self) { dir in
                                let selected = (w.spec.gradientDirection ?? .diagonal) == dir
                                Button {
                                    var s = w.spec
                                    s.gradientDirection = dir
                                    coordinator.updateSpec(s, widgetId: w.id)
                                } label: {
                                    Image(systemName: directionSymbol(dir))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(selected ? .white : .primary)
                                        .frame(width: 30, height: 30)
                                        .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Color(hex: 0x2563EB) : Color.secondary.opacity(0.12)))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(dir.displayName)
                            }
                        }
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Accent")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            let isAuto = (w.spec.accentColor ?? .accent) == .accent
                            Button("Auto") {
                                var s = w.spec
                                s.accentColor = nil
                                coordinator.updateSpec(s, widgetId: w.id)
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 10).frame(height: 28)
                            .background(Capsule().fill(isAuto ? Color(hex: 0x2563EB) : Color.secondary.opacity(0.14)))
                            .foregroundStyle(isAuto ? .white : .primary)
                            .buttonStyle(.plain)

                            ForEach(ColorToken.allCases.filter { $0 != .accent && $0 != .ink && $0 != .muted }, id: \.self) { tok in
                                let c = BrandSurface.tokenColor(tok, on: .adaptive, dark: false, accent: tok)
                                let selected = w.spec.accentColor == tok
                                Button {
                                    var s = w.spec
                                    s.accentColor = tok
                                    coordinator.updateSpec(s, widgetId: w.id)
                                } label: {
                                    Circle().fill(c)
                                        .frame(width: 24, height: 24)
                                        .overlay(Circle().stroke(selected ? Color(hex: 0x2563EB) : Color.secondary.opacity(0.3), lineWidth: selected ? 2.5 : 1))
                                        .padding(2)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(tok.rawValue)
                            }
                        }
                    }
                }

                Divider()

                HStack {
                    Text("Text Color")
                        .font(.system(size: 14, weight: .medium))
                    Spacer()
                    if w.spec.customInkHex != nil {
                        Button("Auto") {
                            var s = w.spec
                            s.customInkHex = nil
                            coordinator.updateSpec(s, widgetId: w.id)
                        }
                        .font(.system(size: 12, weight: .semibold))
                    }
                    ColorPicker(
                        "",
                        selection: Binding(
                            get: { Self.colorFromHex(w.spec.customInkHex) ?? BrandSurface.colors(theme: w.spec.surfaceTheme, dark: false, tinted: false).ink },
                            set: { c in
                                var s = w.spec
                                s.customInkHex = Self.hexString(from: c)
                                coordinator.updateSpec(s, widgetId: w.id)
                            }
                        ),
                        supportsOpacity: false
                    )
                    .labelsHidden()
                }
            }
            .padding(14)
            .groupedCard()
        }
    }
}
