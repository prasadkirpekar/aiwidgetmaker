import SwiftUI
import SharedKit
import UIKit

// LLD §9.2H.2 — Add to Home Screen guide (iOS has NO programmatic pin API).
struct AddToHomeScreenSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    var widgetId: String
    @State private var previewLockScreen = false

    private var widget: StudioWidget? { coordinator.widgets.first(where: { $0.id == widgetId }) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SegmentedControl(options: [(false, "Home Screen"), (true, "Lock Screen")], selection: $previewLockScreen)

                    SectionLabel(text: previewLockScreen ? "3-Step Lock Screen Setup" : "3-Step Home Screen Setup")
                    VStack(spacing: 0) {
                        if previewLockScreen {
                            stepRow("1. Touch & hold your Lock Screen, then tap Customize → Lock Screen")
                            Divider()
                            stepRow("2. Tap the widget box below the clock and add AI Widget Maker")
                            Divider()
                            stepRow("3. While still in Customize mode, tap the placed AI Widget Maker widget to pick \"\(widget?.title ?? "Widget")\"")
                        } else {
                            stepRow("1. Touch & hold your Home Screen, then tap Edit → Add Widget")
                            Divider()
                            stepRow("2. Choose AI Widget Maker (\(coordinator.studioSize.label)) — the gallery shows a generic preview")
                            Divider()
                            stepRow("3. Pick your widget name when prompted (or touch & hold → Edit Widget anytime)")
                        }
                    }.groupedCard()

                    #if DEBUG
                    if !AppGroupStore.shared.isUsingAppGroupContainer {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Color(hex: 0xD97706))
                            Text("App Group container (\(AppGroupStore.groupID)) is not active in this debug build.")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xD97706).opacity(0.12)))
                    }
                    #endif

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Face ID Tip: If AI Widget Maker doesn't appear in Add Widget, long-press the app icon and tap \"Don't Require Face ID\".")
                            .font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.10)))

                    Button("Got It") {
                        dismiss()
                    }.primaryButtonStyle()
                }
                .padding(16)
            }
            .navigationTitle("Add to Home Screen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
        }
    }

    private func stepRow(_ text: String) -> some View {
        Text(text).font(.system(size: 16)).padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 48, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Canvas Previews
#Preview("Add to Home Screen") {
    AddToHomeScreenSheet(widgetId: "w-meeting")
        .environment(PreviewSupport.make())
}

