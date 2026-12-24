import SwiftUI
import SharedKit

struct WidgetSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    var widgetId: String
    var body: some View {
        NavigationStack {
            WidgetSettingsContent(widgetId: widgetId)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

struct WidgetSettingsContent: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    var widgetId: String
    var asPage: Bool = false

    private var widget: StudioWidget? { coordinator.widgets.first(where: { $0.id == widgetId }) }

    var body: some View {
        Group {
            if let w = widget {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        SectionLabel(text: "Connected Source")
                        VStack(spacing: 0) {
                            Button {
                                if asPage { coordinator.path.append(.dataSources) }
                                else { dismiss(); coordinator.path.append(.dataSources) }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Data Source").font(.system(size: 16, weight: .medium))
                                        Text(w.sourcesLabel).font(.system(size: 13)).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    PillBadge(text: w.spec.hasLiveSources ? "Connected" : "Local", tone: w.spec.hasLiveSources ? "green" : "blue")
                                    Image(systemName: "chevron.right").font(.system(size: 14)).foregroundStyle(.secondary)
                                }.padding(.horizontal, 14).frame(minHeight: 56)
                            }.buttonStyle(PressableRowStyle())

                            if FeatureFlags.locationWeather {
                                Divider().padding(.leading, 14)
                                toggleRow(
                                    title: "Location Access",
                                    sub: AppGroupStore.allowRoundedLocation ? "Rounded (~1 km)" : "Disabled for privacy",
                                    value: AppGroupStore.allowRoundedLocation
                                ) { v in
                                    AppGroupStore.allowRoundedLocation = v
                                }
                            }
                            Divider().padding(.leading, 14)
                            toggleRow(
                                title: "Pause After 7 Days Inactive",
                                sub: "Stops background reloads if you haven't opened the app in 7 days",
                                value: AppGroupStore.pauseAfter7DaysInactive
                            ) { v in
                                AppGroupStore.pauseAfter7DaysInactive = v
                            }
                        }.groupedCard()

                        Text("Manage all connected calendars, reminders, and external sources from Data Sources.")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)
                    }
                    .padding(16)
                }
            } else {
                Text("Widget not found.").foregroundStyle(.secondary).padding(24)
            }
        }
        .navigationTitle(asPage ? (widget?.title ?? "Data Source") : "Data Source")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    private func toggleRow(title: String, sub: String, value: Bool, onChange: @escaping (Bool) -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .medium))
                Text(sub).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { value }, set: onChange)).labelsHidden().tint(Color(hex: 0x16A34A))
                .accessibilityLabel(title)
        }.padding(.horizontal, 14).frame(minHeight: 54)
    }
}

#Preview("Data Source Sheet") {
    WidgetSettingsSheet(widgetId: "w-meeting")
        .environment(PreviewSupport.make())
}
