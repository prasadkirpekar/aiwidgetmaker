import SwiftUI

// LLD §9.2C — Inline <Intent> approval card for Auto (iOS) / MCP binding changes.
struct EditAccessEscalationCard: View {
    @Environment(AppCoordinator.self) private var coordinator
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Edit Access Escalation").font(.system(size: 16, weight: .bold))
                Spacer()
                PillBadge(text: "Review Intent", tone: "amber")
            }
            Text("This change asks for:")
                .font(.system(size: 14)).foregroundStyle(.secondary)
            Text("Background updates (Auto) + read-only MCP connection")
                .font(.system(size: 13, design: .monospaced))
                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(uiColor: .secondarySystemBackground)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
            HStack(spacing: 8) {
                Button("Keep Previous") { coordinator.pendingEscalation = false }
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.12)))
                Button("Approve Update") { coordinator.approveEscalation() }
                    .foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 40)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x2563EB)))
            }
            .font(.system(size: 14, weight: .semibold))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0xD97706).opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: 0xD97706).opacity(0.35), lineWidth: 1))
    }
}
