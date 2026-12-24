import SwiftUI
import SharedKit
import UIKit

// My Widgets board — matches Template Gallery's label-free fluid Home Screen Bento scrolling.
struct MyWidgetsBoardView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var showImportSheet = false
    @State private var importText = ""
    @State private var importError: String?
    @State private var renamingWidget: StudioWidget?
    @State private var renameDraft = ""

    private enum BentoRow: Identifiable {
        case pair(StudioWidget, StudioWidget)
        case full(StudioWidget, WidgetFamilySize)

        var id: String {
            switch self {
            case .pair(let a, let b): return "pair-\(a.id)-\(b.id)"
            case .full(let a, let fam): return "full-\(a.id)-\(fam.rawValue)"
            }
        }
    }

    private enum RegularBentoRow: Identifiable {
        case widePair(StudioWidget, WidgetFamilySize, StudioWidget, WidgetFamilySize)
        case smallQuad([StudioWidget])
        case singleWide(StudioWidget, WidgetFamilySize)

        var id: String {
            switch self {
            case .widePair(let a, let fa, let b, let fb): return "rwp-\(a.id)-\(fa.rawValue)-\(b.id)-\(fb.rawValue)"
            case .smallQuad(let list): return "rsq-" + list.map(\.id).joined(separator: "-")
            case .singleWide(let a, let fa): return "rsw-\(a.id)-\(fa.rawValue)"
            }
        }
    }

    private func regularBentoRows(from items: [StudioWidget]) -> [RegularBentoRow] {
        var smalls = items.filter { $0.spec.family == .small && !$0.isLegacyFormat1 }
        var wides = items.filter { $0.spec.family != .small || $0.isLegacyFormat1 }
        var rows: [RegularBentoRow] = []

        while !wides.isEmpty || !smalls.isEmpty {
            if wides.count >= 2 {
                let a = wides.removeFirst()
                let b = wides.removeFirst()
                let fa: WidgetFamilySize = (a.spec.family == .large && !a.isLegacyFormat1) ? .large : .medium
                let fb: WidgetFamilySize = (b.spec.family == .large && !b.isLegacyFormat1) ? .large : .medium
                rows.append(.widePair(a, fa, b, fb))
            } else if let lone = wides.first {
                wides.removeFirst()
                let fa: WidgetFamilySize = (lone.spec.family == .large && !lone.isLegacyFormat1) ? .large : .medium
                rows.append(.singleWide(lone, fa))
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
    private func bentoRows(from items: [StudioWidget]) -> [BentoRow] {
        var smalls = items.filter { $0.spec.family == .small && !$0.isLegacyFormat1 }
        var wides = items.filter { $0.spec.family != .small || $0.isLegacyFormat1 }
        var rows: [BentoRow] = []

        while !wides.isEmpty || !smalls.isEmpty {
            if !wides.isEmpty {
                let wide = wides.removeFirst()
                let fam: WidgetFamilySize = (wide.spec.family == .large && !wide.isLegacyFormat1) ? .large : .medium
                rows.append(.full(wide, fam))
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

    private var filters: [(String, String)] {
        [("all", "All (\(coordinator.widgets.count))"),
         ("home", "Home Screen")]
    }
    private var filtered: [StudioWidget] {
        coordinator.widgets.filter { w in
            switch coordinator.widgetsFilter {
            case "home": return coordinator.isDetectedOnHomeScreen(w)
            case "local": return !w.isAI
            case "ai": return w.isAI
            default: return true
            }
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !coordinator.widgets.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(filters, id: \.0) { f in
                                    ChipButton(title: f.1, isActive: coordinator.widgetsFilter == f.0) { coordinator.widgetsFilter = f.0 }
                                }
                            }
                            .padding(.horizontal, horizontalSizeClass == .regular ? 0 : 20)
                        }
                        .padding(.horizontal, horizontalSizeClass == .regular ? 0 : -20)
                    }
                    if coordinator.widgets.isEmpty {
                        emptyState
                    } else if filtered.isEmpty {
                        VStack(spacing: 10) {
                            Text("No widgets match this filter").font(.system(size: 17, weight: .bold))
                            Button("Show All Widgets") { coordinator.widgetsFilter = "all" }.buttonStyle(SecondaryButtonStyle())
                        }.frame(maxWidth: .infinity).padding(24).groupedCard()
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
                                case .singleWide(let w, let family):
                                    HStack(spacing: 16) {
                                        bentoTile(w, family: family)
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
                                case .full(let w, let family):
                                    bentoTile(w, family: family)
                                }
                            }
                        }
                        .padding(.top, 2)
                    }
                    Color.clear.frame(height: 1).id("scroll-bottom")
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 28)
                .readableContentWidth(960)
            }
            .debugScrollOnAppear(coordinator: coordinator, proxy: proxy)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("My Widgets")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    let targetId = coordinator.draftWidgetId ?? coordinator.widgets.first?.id ?? "w-meeting"
                    coordinator.activeSheet = .addToHome(widgetId: targetId)
                } label: {
                    Image(systemName: "questionmark.circle")
                }
                .accessibilityLabel("How to Add Widgets")
                if FeatureFlags.jsonImportExport {
                    Button("Import") {
                        importText = UIPasteboard.general.string ?? ""
                        importError = nil
                        showImportSheet = true
                    }
                }
                Button {
                    coordinator.newBlankStudio()
                } label: {
                    Text("+ New")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color(hex: 0x2563EB)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Create New Widget")
            }
        }
        .alert("Rename Widget", isPresented: Binding(
            get: { renamingWidget != nil },
            set: { if !$0 { renamingWidget = nil } }
        )) {
            TextField("Widget name", text: $renameDraft)
            Button("Save") {
                if let w = renamingWidget {
                    let trimmed = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        var s = w.spec
                        s.title = String(trimmed.prefix(32))
                        coordinator.updateSpec(s, widgetId: w.id)
                        coordinator.toastMessage("Widget renamed")
                    }
                }
                renamingWidget = nil
            }
            Button("Cancel", role: .cancel) {
                renamingWidget = nil
            }
        }
        .sheet(isPresented: $showImportSheet) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Paste exported AI Widget Maker JSON below. Every node and URL is strictly validated before saving.")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                    TextEditor(text: $importText)
                        .font(.system(size: 12, design: .monospaced))
                        .padding(8)
                        .frame(maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.08)))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.2), lineWidth: 1))
                    if let importError {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.circle.fill")
                            Text(importError).font(.system(size: 13))
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Color(hex: 0xDC2626))
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xDC2626).opacity(0.12)))
                    }
                    HStack(spacing: 10) {
                        Button("Paste Clipboard") {
                            importText = UIPasteboard.general.string ?? ""
                            importError = nil
                        }.secondaryButtonStyle()
                        Button("Import Widget") {
                            let raw = importText
                            Task { @MainActor in
                                do {
                                    let imported = try await coordinator.importWidgetJSON(raw)
                                    showImportSheet = false
                                    coordinator.openWidgetInStudio(imported.id)
                                } catch {
                                    importError = FriendlyError.message(for: error)
                                }
                            }
                        }.primaryButtonStyle()
                        .disabled(importText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(16)
                .navigationTitle("Import Widget JSON")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { showImportSheet = false } }
                }
            }
        }
    }

    @ViewBuilder
    private func bentoTile(_ w: StudioWidget, family: WidgetFamilySize) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if w.isLegacyFormat1 {
                Task { await coordinator.rebuildLegacyWidget(w.id) }
            } else {
                coordinator.openWidgetInStudio(w.id)
            }
        } label: {
            if w.isLegacyFormat1 {
                LegacyWidgetCardView(title: w.title, family: family)
                    .frame(height: 158)
                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.08), radius: 10, x: 0, y: 4)
                    .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            } else {
                ScaledWidgetPreview(
                    spec: w.spec,
                    state: w.state,
                    family: family,
                    cornerRadius: 22
                )
                .allowsHitTesting(false)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.08), radius: 10, x: 0, y: 4)
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
        }
        .buttonStyle(MyWidgetsBentoPressStyle())
        .contextMenu {
            Button {
                renameDraft = w.title
                renamingWidget = w
            } label: {
                Label("Rename", systemImage: "pencil")
            }
            Button { coordinator.activeSheet = .addToHome(widgetId: w.id) } label: {
                Label("Add to Home Screen", systemImage: "plus.square.on.square")
            }
            Button { coordinator.duplicateWidget(w.id) } label: {
                Label("Duplicate", systemImage: "doc.on.doc")
            }
            Button { coordinator.copyWidgetForExternalAI(w.id) } label: {
                Label("Edit with ChatGPT / Claude", systemImage: "sparkles")
            }
            Divider()
            Button(role: .destructive) { coordinator.deleteWidget(w.id) } label: {
                Label("Delete Widget", systemImage: "trash")
            }
        }
        .accessibilityLabel(w.title)
        .accessibilityHint("Open in Studio to edit")
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Text("No Widgets Yet").font(.system(size: 19, weight: .bold))
            Text("Create your first custom widget or explore starter templates.")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            VStack(spacing: 10) {
                Button("Create New Widget") { coordinator.newBlankStudio() }.primaryButtonStyle()
                Button("Browse Templates") { coordinator.activeView = .gallery }.secondaryButtonStyle()
            }
        }
        .padding(24).frame(maxWidth: .infinity)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [6, 4])))
    }

    private func utilRow(icon: String, tint: Color = Color(hex: 0x2563EB), title: String, sub: String, right: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 9).fill(tint.opacity(0.14))).foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 16, weight: .medium))
                    Text(sub).font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer()
                Text(right).font(.system(size: 14)).foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.system(size: 14)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14).frame(minHeight: 56)
        }
        .buttonStyle(.plain)
    }
}

private struct MyWidgetsBentoPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

// MARK: - Canvas Previews
#Preview("My Widgets") {
    MyWidgetsBoardView()
        .environment(PreviewSupport.make())
}
#Preview("My Widgets — Empty") {
    MyWidgetsBoardView()
        .environment(PreviewSupport.make(seeded: false))
}
#Preview("My Widgets — Dark") {
    MyWidgetsBoardView()
        .environment(PreviewSupport.make(appearance: .dark))
        .preferredColorScheme(.dark)
}

