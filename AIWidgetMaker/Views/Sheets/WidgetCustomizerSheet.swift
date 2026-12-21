import SwiftUI
import SharedKit

/// Dedicated manual visual & content customizer (0 credits).
/// Option B layout: unified Small|Medium|Large|Lock bar, floating appearance
/// cycle pill inside the preview stage, and 3 crisp tabs: Theme | Style | Content.
struct WidgetCustomizerSheet: View {
    @Environment(AppCoordinator.self) var coordinator
    @Environment(\.dismiss) private var dismiss
    var widgetId: String

    private enum PreviewTarget: String, CaseIterable, Hashable {
        case small = "Small"
        case medium = "Medium"
        case large = "Large"
        case lock = "Lock"
    }

    private enum Tab: String, CaseIterable, Hashable {
        case theme = "Theme"
        case style = "Style"
        case content = "Content"
    }

    struct StylePreset: Identifiable {
        var id: String
        var name: String
        var bg: String
        var end: String?
        var ink: String
        var font: FontDesignToken
        var border: WidgetBorderStyle
        var pattern: BackgroundPatternToken
        var dir: GradientDirectionToken
    }

    let stylePresets: [StylePreset] = [
        .init(id: "minimal", name: "Minimal", bg: "FFFFFF", end: nil, ink: "0F172A", font: .system, border: .thin, pattern: .none, dir: .vertical),
        .init(id: "midnight", name: "Midnight", bg: "0B1020", end: "1E293B", ink: "F8FAFC", font: .rounded, border: .glow, pattern: .dots, dir: .diagonal),
        .init(id: "sunset", name: "Sunset", bg: "9F1239", end: "D97706", ink: "FFFBEB", font: .avenirNext, border: .none, pattern: .none, dir: .diagonal),
        .init(id: "paper", name: "Paper", bg: "FBF7EE", end: "F2EAD7", ink: "292524", font: .georgia, border: .inset, pattern: .grid, dir: .vertical),
        .init(id: "neon", name: "Neon", bg: "09090B", end: "18181B", ink: "D9F99D", font: .menlo, border: .glow, pattern: .grid, dir: .radial),
        .init(id: "forest", name: "Forest", bg: "064E3B", end: "0F766E", ink: "ECFDF5", font: .optima, border: .inset, pattern: .stripes, dir: .diagonal),
    ]

    @State private var previewTarget: PreviewTarget = .medium
    @State private var previewSurface: WidgetSurfaceMode = .light
    @State private var activeTab: Tab = .theme
    @State var newChecklistItemDraft: [String: String] = [:]

    private var widget: StudioWidget? {
        coordinator.widgets.first(where: { $0.id == widgetId })
    }

    var body: some View {
        NavigationStack {
            Group {
                if let w = widget {
                    VStack(spacing: 0) {
                        // Unified size/lock bar + preview stage
                        VStack(spacing: 10) {
                            SegmentedControl(
                                options: PreviewTarget.allCases.map { ($0, $0.rawValue) },
                                selection: Binding(
                                    get: { previewTarget },
                                    set: { next in
                                        previewTarget = next
                                        switch next {
                                        case .small:
                                            var s = w.spec; s.preferredFamily = .small
                                            coordinator.updateSpec(s, widgetId: w.id)
                                        case .medium:
                                            var s = w.spec; s.preferredFamily = .medium
                                            coordinator.updateSpec(s, widgetId: w.id)
                                        case .large:
                                            var s = w.spec; s.preferredFamily = .large
                                            coordinator.updateSpec(s, widgetId: w.id)
                                        case .lock:
                                            break // Don't overwrite preferred Home Screen size when peeking at Lock Screen
                                        }
                                    }
                                )
                            )

                            previewStage(w)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 10)
                        .background(Color(uiColor: .systemGroupedBackground))

                        // 3-tab switch: Theme | Style | Content
                        SegmentedControl(
                            options: Tab.allCases.map { ($0, $0.rawValue) },
                            selection: $activeTab
                        )
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)
                        .background(Color(uiColor: .systemGroupedBackground))
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(Color.primary.opacity(0.06))
                                .frame(height: 0.5)
                        }

                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                switch activeTab {
                                case .theme:
                                    themeTab(w)
                                case .style:
                                    styleTab(w)
                                case .content:
                                    contentTab(w)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 14)
                            .padding(.bottom, 28)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .background(Color(uiColor: .systemGroupedBackground))
                    }
                    .navigationTitle("Customize")
                    .navigationBarTitleDisplayMode(.inline)
                    .onAppear {
                        switch w.spec.preferredFamily ?? .medium {
                        case .small: previewTarget = .small
                        case .medium: previewTarget = .medium
                        case .large: previewTarget = .large
                        }
                    }
                    .toolbar {
                        if previewTarget != .lock {
                            ToolbarItem(placement: .topBarLeading) {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.16)) {
                                        previewSurface = nextSurface(previewSurface)
                                    }
                                } label: {
                                    Image(systemName: surfaceIcon(previewSurface))
                                        .font(.system(size: 16, weight: .semibold))
                                }
                                .accessibilityLabel("Cycle appearance: \(previewSurface.label)")
                            }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { dismiss() }
                                .fontWeight(.semibold)
                        }
                    }
                } else {
                    Text("Widget not found")
                        .foregroundStyle(.secondary)
                        .padding()
                }
            }
        }
    }

    // MARK: - Preview Stage

    @ViewBuilder
    private func previewStage(_ w: StudioWidget) -> some View {
        switch previewTarget {
        case .lock:
            LockScreenAccessoryPreview(spec: w.spec, snapshot: w.snapshot)
        case .small, .medium, .large:
            let family: WidgetFamilySize = previewTarget == .small ? .small : (previewTarget == .large ? .large : .medium)
            ScaledWidgetPreview(
                spec: w.spec,
                snapshot: w.snapshot,
                surfaceMode: previewSurface,
                family: family,
                maxHeight: family == .large ? 250 : 178,
                cornerRadius: 22
            )
            .id("\(w.id)-\(w.spec.fontDesign?.rawValue ?? "system")-\(w.spec.accentColor?.rawValue ?? "auto")-\(w.spec.borderStyle?.rawValue ?? "none")-\(w.spec.backgroundPattern?.rawValue ?? "none")-\(w.spec.typographyScale.rawValue)")
            .shadow(color: .black.opacity(0.10), radius: 12, x: 0, y: 5)
            .animation(.easeInOut(duration: 0.18), value: previewTarget)
        }
    }

    // MARK: - Helpers

    private func nextSurface(_ mode: WidgetSurfaceMode) -> WidgetSurfaceMode {
        switch mode {
        case .light, .default: return .dark
        case .dark: return .tinted
        case .tinted: return .light
        }
    }

    private func surfaceIcon(_ mode: WidgetSurfaceMode) -> String {
        switch mode {
        case .light, .default: return "sun.max.fill"
        case .dark: return "moon.fill"
        case .tinted: return "drop.halffull"
        }
    }

    func directionSymbol(_ dir: GradientDirectionToken) -> String {
        switch dir {
        case .vertical: return "arrow.down"
        case .diagonal: return "arrow.down.right"
        case .horizontal: return "arrow.right"
        case .radial: return "circle.inset.filled"
        }
    }

    static func chipFont(for token: FontDesignToken, size: CGFloat) -> Font {
        if let custom = token.customFontName(bold: false) {
            return .custom(custom, size: size)
        }
        switch token {
        case .rounded: return .system(size: size, weight: .semibold, design: .rounded)
        case .serif: return .system(size: size, weight: .semibold, design: .serif)
        case .monospaced: return .system(size: size, weight: .semibold, design: .monospaced)
        default: return .system(size: size, weight: .semibold, design: .default)
        }
    }

    static func colorFromHex(_ raw: String?) -> Color? {
        guard let raw else { return nil }
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard clean.count == 6, let val = UInt32(clean, radix: 16) else { return nil }
        return Color(
            red: Double((val >> 16) & 0xFF) / 255.0,
            green: Double((val >> 8) & 0xFF) / 255.0,
            blue: Double(val & 0xFF) / 255.0
        )
    }

    static func hexString(from color: Color) -> String {
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "%02X%02X%02X", Int(round(r * 255)), Int(round(g * 255)), Int(round(b * 255)))
    }

    func humanizeKey(_ key: String) -> String {
        let spaced = key.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)
            .replacingOccurrences(of: "_", with: " ")
        return spaced.prefix(1).uppercased() + spaced.dropFirst()
    }
}

#Preview("Widget Customizer") {
    WidgetCustomizerSheet(widgetId: "w-launch")
        .environment(PreviewSupport.make())
}
