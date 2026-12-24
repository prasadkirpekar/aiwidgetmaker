import SwiftUI
import SharedKit
import UIKit

// Label-free iOS Home Screen Bento Gallery + live Tap-to-Preview Sheet.
struct TemplateGalleryView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedTemplate: SeedTemplates.GalleryTemplate?

    /// Normalizes for search: lowercase, alphanumerics only, so "wifi"
    /// matches "Wi-Fi" and "rings" (stemmed to "ring") matches "Ring".
    private static func normalized(_ s: String) -> String {
        s.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static func stemmedTokens(_ raw: String) -> [String] {
        raw.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map { tok in
                let t = String(tok)
                return t.count > 3 && t.hasSuffix("s") ? String(t.dropLast()) : t
            }
            .filter { !$0.isEmpty }
    }

    private var availableCategories: [String] {
        let preferredOrder = ["Aesthetic", "Habits", "Productivity", "Countdowns", "Finance", "Fun & Social", "Daily Life", "Health", "Work"]
        let present = Set(coordinator.galleryTemplates.map(\.category))
        var ordered = preferredOrder.filter { present.contains($0) }
        let extras = present.subtracting(preferredOrder).sorted()
        ordered.append(contentsOf: extras)
        return ["all"] + ordered
    }

    private var filtered: [SeedTemplates.GalleryTemplate] {
        let tokens = Self.stemmedTokens(coordinator.gallerySearch)
        return coordinator.galleryTemplates.filter { tpl in
            let cat = coordinator.galleryFilter == "all" || tpl.category == coordinator.galleryFilter
            guard cat else { return false }
            if tokens.isEmpty { return true }
            let haystack = Self.normalized([tpl.title, tpl.subtitle, tpl.category].joined(separator: " "))
            return tokens.allSatisfy { haystack.contains($0) }
        }
    }

    private enum BentoRow: Identifiable {
        case pair(SeedTemplates.GalleryTemplate, SeedTemplates.GalleryTemplate)
        case full(SeedTemplates.GalleryTemplate, WidgetFamilySize)

        var id: String {
            switch self {
            case .pair(let a, let b): return "pair-\(a.id)-\(b.id)"
            case .full(let a, let fam): return "full-\(a.id)-\(fam.rawValue)"
            }
        }
    }

    private enum RegularBentoRow: Identifiable {
        case widePair(SeedTemplates.GalleryTemplate, WidgetFamilySize, SeedTemplates.GalleryTemplate, WidgetFamilySize)
        case smallQuad([SeedTemplates.GalleryTemplate])
        case singleWide(SeedTemplates.GalleryTemplate, WidgetFamilySize)

        var id: String {
            switch self {
            case .widePair(let a, let fa, let b, let fb): return "rwp-\(a.id)-\(fa.rawValue)-\(b.id)-\(fb.rawValue)"
            case .smallQuad(let list): return "rsq-" + list.map(\.id).joined(separator: "-")
            case .singleWide(let a, let fa): return "rsw-\(a.id)-\(fa.rawValue)"
            }
        }
    }

    private func regularBentoRows(from templates: [SeedTemplates.GalleryTemplate]) -> [RegularBentoRow] {
        var smalls = templates.filter { $0.family == .small }
        var wides = templates.filter { $0.family != .small }
        var rows: [RegularBentoRow] = []

        while !wides.isEmpty || !smalls.isEmpty {
            if wides.count >= 2 {
                let a = wides.removeFirst()
                let b = wides.removeFirst()
                rows.append(.widePair(a, a.family == .large ? .large : .medium, b, b.family == .large ? .large : .medium))
            } else if let lone = wides.first {
                wides.removeFirst()
                rows.append(.singleWide(lone, lone.family == .large ? .large : .medium))
            }
            if !smalls.isEmpty {
                let count = min(4, smalls.count)
                let slice = Array(smalls.prefix(count))
                smalls.removeFirst(count)
                rows.append(.smallQuad(slice))
            }
        }
        return rows
    }

    /// Alternating iOS Home Screen rhythm: 1 full-width (M/L) -> 1 small pair (S+S) -> repeat.
    private func bentoRows(from templates: [SeedTemplates.GalleryTemplate]) -> [BentoRow] {
        var smalls = templates.filter { $0.family == .small }
        var wides = templates.filter { $0.family != .small }
        var rows: [BentoRow] = []

        while !wides.isEmpty || !smalls.isEmpty {
            if !wides.isEmpty {
                let wide = wides.removeFirst()
                rows.append(.full(wide, wide.family == .large ? .large : .medium))
            }
            if smalls.count >= 2 {
                let left = smalls.removeFirst()
                let right = smalls.removeFirst()
                rows.append(.pair(left, right))
            } else if wides.isEmpty, let lone = smalls.first {
                smalls.removeFirst()
                rows.append(.full(lone, .medium))
            }
        }
        return rows
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(coordinator.galleryTemplates.isEmpty
                         ? "Explore ready-to-use widgets from the cloud gallery."
                         : "\(coordinator.galleryTemplates.count) ready-to-use widgets — customize any template anytime.")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                            TextField("Search templates...", text: Binding(get: { coordinator.gallerySearch }, set: { coordinator.gallerySearch = $0 }))
                            if !coordinator.gallerySearch.isEmpty {
                                Button { coordinator.gallerySearch = "" } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                                        .frame(width: 36, height: 36)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(uiColor: .secondarySystemGroupedBackground)))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.08), lineWidth: 1))

                        if !coordinator.galleryTemplates.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(availableCategories, id: \.self) { c in
                                        ChipButton(title: c == "all" ? "All" : c, isActive: coordinator.galleryFilter == c) { coordinator.galleryFilter = c }
                                    }
                                }
                                .padding(.horizontal, horizontalSizeClass == .regular ? 0 : 20)
                            }
                            .padding(.horizontal, horizontalSizeClass == .regular ? 0 : -20)
                        }

                        if coordinator.galleryTemplates.isEmpty && coordinator.isRefreshingTemplates {
                            VStack(spacing: 14) {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
                                    .frame(height: 158)
                                HStack(spacing: 12) {
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .fill(Color(uiColor: .secondarySystemGroupedBackground))
                                        .aspectRatio(1, contentMode: .fit)
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .fill(Color(uiColor: .secondarySystemGroupedBackground))
                                        .aspectRatio(1, contentMode: .fit)
                                }
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
                                    .frame(height: 158)
                                ProgressView("Loading templates…")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 6)
                            }
                            .padding(.top, 2)
                        } else if coordinator.galleryTemplates.isEmpty && !coordinator.isRefreshingTemplates {
                            VStack(spacing: 12) {
                                Image(systemName: "icloud.slash")
                                    .font(.system(size: 28))
                                    .foregroundStyle(.secondary)
                                Text("Couldn't load templates")
                                    .font(.system(size: 17, weight: .bold))
                                Text(coordinator.templatesLoadError ?? "Check your connection and try again.")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                Button {
                                    Task { await coordinator.refreshTemplates(force: true) }
                                } label: {
                                    Text("Try Again")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 22)
                                        .frame(minHeight: 44)
                                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0x2563EB)))
                                }
                                .buttonStyle(.plain)
                                .padding(.top, 4)
                            }
                            .padding(24)
                            .frame(maxWidth: .infinity)
                            .groupedCard()
                        } else if filtered.isEmpty {
                            VStack(spacing: 8) {
                                Text("No templates found").font(.system(size: 17, weight: .bold))
                                Text("Try clearing your search or switching categories.").font(.system(size: 14)).foregroundStyle(.secondary)
                            }
                            .padding(24)
                            .frame(maxWidth: .infinity)
                            .groupedCard()
                        } else if horizontalSizeClass == .regular {
                            LazyVStack(spacing: 16) {
                                ForEach(regularBentoRows(from: filtered)) { row in
                                    switch row {
                                    case .widePair(let left, let lf, let right, let rf):
                                        HStack(alignment: .top, spacing: 16) {
                                            bentoTile(left, family: lf)
                                                .frame(maxWidth: .infinity)
                                            bentoTile(right, family: rf)
                                                .frame(maxWidth: .infinity)
                                        }
                                    case .smallQuad(let items):
                                        HStack(spacing: 16) {
                                            ForEach(0..<4, id: \.self) { i in
                                                if i < items.count {
                                                    bentoTile(items[i], family: .small)
                                                        .frame(maxWidth: .infinity)
                                                } else {
                                                    Color.clear.frame(maxWidth: .infinity)
                                                }
                                            }
                                        }
                                    case .singleWide(let tpl, let family):
                                        HStack(spacing: 16) {
                                            bentoTile(tpl, family: family)
                                                .frame(maxWidth: .infinity)
                                            Color.clear.frame(maxWidth: .infinity)
                                        }
                                    }
                                }
                            }
                            .padding(.top, 4)
                        } else {
                            LazyVStack(spacing: 14) {
                                ForEach(bentoRows(from: filtered)) { row in
                                    switch row {
                                    case .pair(let left, let right):
                                        HStack(spacing: 12) {
                                            bentoTile(left, family: .small)
                                            bentoTile(right, family: .small)
                                        }
                                    case .full(let tpl, let family):
                                        bentoTile(tpl, family: family)
                                    }
                                }
                            }
                            .padding(.top, 2)
                        }
                        Color.clear.frame(height: 1).id("scroll-bottom")
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                    .readableContentWidth(960)
                }
                .scrollDismissesKeyboard(.interactively)
                .refreshable {
                    await coordinator.refreshTemplates(force: true)
                }
                .onAppear {
                    if let previewId = coordinator.debugOpenPreviewTemplateId {
                        coordinator.debugOpenPreviewTemplateId = nil
                        selectedTemplate = coordinator.galleryTemplates.first(where: { $0.id == previewId })
                    }
                }
                .debugScrollOnAppear(coordinator: coordinator, proxy: proxy)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Templates")
        .navigationBarTitleDisplayMode(.large)
        .task {
            await coordinator.refreshTemplates()
        }
        .sheet(item: $selectedTemplate) { tpl in
            TemplatePreviewSheet(template: tpl)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func bentoTile(_ tpl: SeedTemplates.GalleryTemplate, family: WidgetFamilySize) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            selectedTemplate = tpl
        } label: {
            ScaledWidgetPreview(
                spec: tpl.spec,
                state: tpl.initialState,
                family: family,
                cornerRadius: 22
            )
            .allowsHitTesting(false)
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.08), radius: 10, x: 0, y: 4)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(BentoPressStyle())
        .accessibilityLabel(tpl.title)
        .accessibilityHint("Preview and customize template")
    }
}

private struct BentoPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

// MARK: - Tap-to-Preview Sheet

private struct TemplatePreviewSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    let template: SeedTemplates.GalleryTemplate

    @State private var selectedFamily: WidgetFamilySize
    @State private var demoState: WidgetState

    init(template: SeedTemplates.GalleryTemplate) {
        self.template = template
        _selectedFamily = State(initialValue: template.family)
        _demoState = State(initialValue: template.initialState)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(template.title)
                        .font(.system(size: 22, weight: .bold))
                        .lineLimit(2)
                    Text(template.category)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.primary.opacity(0.08)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 16)

            // Size toggle
            SegmentedControl(
                options: [
                    (WidgetFamilySize.small, "Small"),
                    (.medium, "Medium"),
                    (.large, "Large"),
                ],
                selection: $selectedFamily
            )
            .padding(.horizontal, 20)

            // Floating interactive widget stage (no outer white box)
            Spacer(minLength: 16)
            VStack(spacing: 14) {
                ScaledWidgetPreview(
                    spec: template.spec,
                    state: demoState,
                    surfaceMode: .default,
                    family: selectedFamily,
                    maxHeight: selectedFamily == .large ? 320 : 190,
                    cornerRadius: 22
                ) { action in
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    demoState = WidgetRuntime.applyAction(spec: template.spec, state: demoState, action: action)
                }
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.12), radius: 16, x: 0, y: 6)
                .animation(.easeInOut(duration: 0.2), value: selectedFamily)

                Label("Tap buttons inside to try live", systemImage: "hand.tap")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            Spacer(minLength: 16)

            // Description + CTAs
            VStack(spacing: 16) {
                Text(template.subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)

                VStack(spacing: 10) {
                    Button {
                        dismiss()
                        coordinator.useTemplate(template, customize: true, preferredFamily: selectedFamily)
                    } label: {
                        Text("Customize in Studio")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(hex: 0x2563EB)))
                    }
                    .buttonStyle(.plain)

                    Button {
                        dismiss()
                        coordinator.useTemplate(template, customize: false, preferredFamily: selectedFamily)
                    } label: {
                        Text("Add to My Widgets")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }
}

// MARK: - Canvas Previews
#Preview("Gallery") {
    TemplateGalleryView()
        .environment(PreviewSupport.make())
}
#Preview("Gallery — Dark") {
    TemplateGalleryView()
        .environment(PreviewSupport.make(appearance: .dark))
        .preferredColorScheme(.dark)
}
