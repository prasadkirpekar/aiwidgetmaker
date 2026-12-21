import SwiftUI
import SharedKit
import UIKit

// LLD §9.2D — My Widgets board (card grid, filters, Ask | Edit).
struct MyWidgetsBoardView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @State private var showImportSheet = false
    @State private var importText = ""
    @State private var importError: String?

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
                            .padding(.horizontal, 20)
                        }
                        .padding(.horizontal, -20)
                    }
                    if coordinator.widgets.isEmpty {
                        emptyState
                    } else if filtered.isEmpty {
                        VStack(spacing: 10) {
                            Text("No widgets match this filter").font(.system(size: 17, weight: .bold))
                            Button("Show All Widgets") { coordinator.widgetsFilter = "all" }.buttonStyle(SecondaryButtonStyle())
                        }.frame(maxWidth: .infinity).padding(24).groupedCard()
                    } else {
                        LazyVStack(spacing: 16) {
                            ForEach(filtered) { w in
                                let family = w.spec.preferredFamily ?? .medium
                                WidgetCardView(widget: w, size: family, constrainToWidgetFrame: true) {
                                    coordinator.openWidgetInStudio(w.id)
                                }
                            }
                        }
                    }
                    Color.clear.frame(height: 1).id("scroll-bottom")
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 28)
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
                            do {
                                let imported = try coordinator.importWidgetJSON(importText)
                                showImportSheet = false
                                coordinator.openWidgetInStudio(imported.id)
                            } catch {
                                importError = FriendlyError.message(for: error)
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

