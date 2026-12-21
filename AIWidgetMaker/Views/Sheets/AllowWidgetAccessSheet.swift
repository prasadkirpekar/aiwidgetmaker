import SwiftUI

// LLD §9.2H.6 — Scoped read-only source grant + external domain + tap-again reminder.
struct AllowWidgetAccessSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    var sourceName: String

    private var lowerSource: String { sourceName.lowercased() }

    private var scopeDescription: String {
        if lowerSource.contains("mcp") {
            return "your MCP server (read-only)"
        }
        if lowerSource.contains("health") {
            return "On-device Apple Health (read-only while unlocked)"
        }
        if lowerSource.contains("weather") || lowerSource.contains("location") {
            return "Open-Meteo weather (rounded ~1 km location)"
        }
        return "On-device Apple Calendar & Reminders (read-only)"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Requested Permissions").font(.system(size: 16, weight: .bold))
                        Text("• \(sourceName) — Read-only sync")
                        Text("• Scope: \(scopeDescription)")
                        Text("• Background AI Summary: 1 credit/refresh (if enabled) · pauses after 7d inactive")
                    }
                    .font(.system(size: 14)).foregroundStyle(.secondary)
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading).groupedCard()

                    Text("Write actions (like deleting or sending messages) always require Tap again confirmation.")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.10)))

                    Button("Allow & Activate Widget") {
                        if lowerSource.contains("calendar") || lowerSource.contains("reminder") {
                            Task { await coordinator.setNativeSourceEnabled(id: "ns-cal", enabled: true) }
                        } else if lowerSource.contains("health") {
                            Task { await coordinator.setNativeSourceEnabled(id: "ns-health", enabled: true) }
                        } else if lowerSource.contains("location") || lowerSource.contains("weather") {
                            Task { await coordinator.setNativeSourceEnabled(id: "ns-loc", enabled: true) }
                        }
                        dismiss()
                        coordinator.toastMessage("Widget access activated (read-only)")
                    }.primaryButtonStyle()
                    Button("Keep Paused") { dismiss() }.secondaryButtonStyle()
                }
                .padding(16)
            }
            .navigationTitle("Allow Widget Access")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } } }
        }
    }
}

// MARK: - Canvas Previews
#Preview("Allow Widget Access") {
    AllowWidgetAccessSheet(sourceName: "your Remote MCP server")
        .environment(PreviewSupport.make())
}

