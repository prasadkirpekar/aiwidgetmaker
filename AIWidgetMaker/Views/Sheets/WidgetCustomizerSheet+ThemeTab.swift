import SwiftUI
import SharedKit

extension WidgetCustomizerSheet {
    func themeTab(_ w: StudioWidget) -> some View {
        let isGradient = w.spec.style.custom?.bgEnd != nil || w.spec.style.gradientTo != nil

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Presets").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(stylePresets) { preset in
                            Button {
                                var s = w.spec
                                s.style.custom = CustomPalette(bg: preset.bg, bgEnd: preset.end, ink: preset.ink)
                                s.style.font = preset.font
                                s.style.border = preset.border
                                s.style.pattern = preset.pattern
                                s.style.gradientDirection = preset.dir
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
                                        .fill(LinearGradient(
                                            colors: [
                                                Self.colorFromHex(preset.bg) ?? .blue,
                                                Self.colorFromHex(preset.end ?? preset.bg) ?? .blue,
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ))
                                )
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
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
                        Text("Background").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        Spacer()
                        ColorPicker(
                            "",
                            selection: Binding(
                                get: { Self.colorFromHex(w.spec.style.custom?.bg) ?? BrandSurface.colors(theme: w.spec.style.theme, dark: false, tinted: false).background },
                                set: { c in
                                    var s = w.spec
                                    var custom = s.style.custom ?? CustomPalette()
                                    custom.bg = Self.hexString(from: c)
                                    s.style.custom = custom.isEmpty ? nil : custom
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
                                let selected = w.spec.style.custom?.bg == nil && w.spec.style.theme == theme
                                Button {
                                    var s = w.spec
                                    s.style.theme = theme
                                    if var custom = s.style.custom {
                                        custom.bg = nil
                                        custom.ink = nil
                                        s.style.custom = custom.isEmpty ? nil : custom
                                    }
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
                                if s.style.custom?.bgEnd == nil && s.style.gradientTo == nil {
                                    s.style.gradientTo = .plum
                                }
                            } else {
                                s.style.gradientTo = nil
                                if var custom = s.style.custom {
                                    custom.bgEnd = nil
                                    s.style.custom = custom.isEmpty ? nil : custom
                                }
                            }
                            coordinator.updateSpec(s, widgetId: w.id)
                        }
                    )
                )

                if isGradient {
                    HStack(spacing: 10) {
                        Text("End Color").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        ColorPicker(
                            "",
                            selection: Binding(
                                get: {
                                    Self.colorFromHex(w.spec.style.custom?.bgEnd)
                                        ?? BrandSurface.colors(theme: w.spec.style.gradientTo ?? w.spec.style.theme, dark: false, tinted: false).background
                                },
                                set: { c in
                                    var s = w.spec
                                    var custom = s.style.custom ?? CustomPalette()
                                    custom.bgEnd = Self.hexString(from: c)
                                    s.style.custom = custom.isEmpty ? nil : custom
                                    coordinator.updateSpec(s, widgetId: w.id)
                                }
                            ),
                            supportsOpacity: false
                        )
                        .labelsHidden()
                        Spacer()
                        HStack(spacing: 4) {
                            ForEach(GradientDirectionToken.allCases, id: \.self) { dir in
                                let selected = (w.spec.style.gradientDirection ?? .diagonal) == dir
                                Button {
                                    var s = w.spec
                                    s.style.gradientDirection = dir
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
                    Text("Accent").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            let isAuto = (w.spec.style.accent ?? .accent) == .accent
                            Button("Auto") {
                                var s = w.spec
                                s.style.accent = nil
                                coordinator.updateSpec(s, widgetId: w.id)
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 10).frame(height: 28)
                            .background(Capsule().fill(isAuto ? Color(hex: 0x2563EB) : Color.secondary.opacity(0.14)))
                            .foregroundStyle(isAuto ? .white : .primary)
                            .buttonStyle(.plain)

                            ForEach(ColorToken.allCases.filter { $0 != .accent && $0 != .ink && $0 != .muted }, id: \.self) { tok in
                                let c = BrandSurface.tokenColor(tok, on: .adaptive, dark: false, accent: tok)
                                let selected = w.spec.style.accent == tok
                                Button {
                                    var s = w.spec
                                    s.style.accent = tok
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
                    Text("Text Color").font(.system(size: 14, weight: .medium))
                    Spacer()
                    if w.spec.style.custom?.ink != nil {
                        Button("Auto") {
                            var s = w.spec
                            if var custom = s.style.custom {
                                custom.ink = nil
                                s.style.custom = custom.isEmpty ? nil : custom
                            }
                            coordinator.updateSpec(s, widgetId: w.id)
                        }
                        .font(.system(size: 12, weight: .semibold))
                    }
                    ColorPicker(
                        "",
                        selection: Binding(
                            get: { Self.colorFromHex(w.spec.style.custom?.ink) ?? BrandSurface.colors(theme: w.spec.style.theme, dark: false, tinted: false).ink },
                            set: { c in
                                var s = w.spec
                                var custom = s.style.custom ?? CustomPalette()
                                custom.ink = Self.hexString(from: c)
                                s.style.custom = custom.isEmpty ? nil : custom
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
