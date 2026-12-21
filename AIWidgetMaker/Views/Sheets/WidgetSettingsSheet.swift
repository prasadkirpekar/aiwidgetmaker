import SwiftUI
import SharedKit

// Per-widget Data Source sheet (Studio database icon) + pushed Inspector.
// Styling & content live in WidgetCustomizerSheet; Rename/Duplicate/Delete live
// in the My Widgets context menu.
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
    @State private var showDomainsEditor = false
    @State private var newDomain = ""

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
                                    PillBadge(text: "Connected", tone: "green")
                                    Image(systemName: "chevron.right").font(.system(size: 14)).foregroundStyle(.secondary)
                                }.padding(.horizontal, 14).frame(minHeight: 56)
                            }.buttonStyle(PressableRowStyle())

                            if FeatureFlags.remoteDataSourcesAndMCP {
                                Divider().padding(.leading, 14)
                                Button { showDomainsEditor = true } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Allowed websites").font(.system(size: 16, weight: .medium))
                                            Text("Sites your widget can open").font(.system(size: 13)).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text(w.externalDomainLabel).font(.system(size: 13, design: .monospaced)).foregroundStyle(.secondary)
                                        Image(systemName: "chevron.right").font(.system(size: 14)).foregroundStyle(.secondary)
                                    }.padding(.horizontal, 14).frame(minHeight: 56)
                                }.buttonStyle(PressableRowStyle())
                                Divider().padding(.leading, 14)
                                toggleRow(title: "Confirm Before Write Actions", sub: "Tap twice to confirm", value: w.spec.confirmWriteActions) { v in
                                    var s = w.spec; s.confirmWriteActions = v; coordinator.updateSpec(s, widgetId: w.id)
                                }
                            }
                            if FeatureFlags.locationWeather {
                                Divider().padding(.leading, 14)
                                toggleRow(title: "Location Access", sub: w.spec.allowRoundedLocation ? "Rounded (~1 km)" : "Disabled for privacy", value: w.spec.allowRoundedLocation) { v in
                                    var s = w.spec; s.allowRoundedLocation = v; coordinator.updateSpec(s, widgetId: w.id)
                                }
                            }
                        }.groupedCard()
                        .sheet(isPresented: $showDomainsEditor) { domainsEditor(w) }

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

    private func domainsEditor(_ w: StudioWidget) -> some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                if w.spec.allowedDomains.isEmpty {
                    Text("No websites allowed yet. Widgets can only open domains listed here.")
                        .font(.system(size: 14)).foregroundStyle(.secondary)
                }
                ForEach(w.spec.allowedDomains, id: \.self) { domain in
                    HStack(spacing: 10) {
                        Text(domain).font(.system(size: 15, design: .monospaced))
                        Spacer()
                        Button(role: .destructive) {
                            var s = w.spec
                            s.allowedDomains.removeAll { $0 == domain }
                            coordinator.updateSpec(s, widgetId: w.id)
                            coordinator.toastMessage("Allowed websites updated")
                        } label: {
                            Image(systemName: "minus.circle.fill").font(.system(size: 20))
                        }
                        .accessibilityLabel("Remove \(domain)")
                    }
                }
                HStack(spacing: 8) {
                    TextField("example.com", text: $newDomain)
                        .font(.system(size: 15, design: .monospaced))
                        .autocapitalization(.none)
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.10)))
                    Button("Add") {
                        let d = newDomain.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        guard !d.isEmpty, !d.contains(" "), !d.contains("/"), d.contains("."), !w.spec.allowedDomains.contains(d) else {
                            coordinator.toastMessage("Enter a valid hostname like example.com")
                            return
                        }
                        var s = w.spec
                        s.allowedDomains.append(d)
                        coordinator.updateSpec(s, widgetId: w.id)
                        newDomain = ""
                        coordinator.toastMessage("Allowed websites updated")
                    }
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x2563EB)))
                    .disabled(newDomain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Spacer()
            }
            .padding(16)
            .navigationTitle("Allowed Websites")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { showDomainsEditor = false } } }
        }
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
