import SwiftUI
import SharedKit

// LLD §9.2H.5 — Guideline 5.1.2(i) disclosure. Blocks the first AI request.
struct AIConsentSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss

    private var neverSentBody: String {
        var bullets: [String] = []
        bullets.append(FeatureFlags.remoteDataSourcesAndMCP
                       ? "• iOS Keychain credentials & Remote MCP bearer tokens"
                       : "• Your saved API keys and private credentials")
        if FeatureFlags.healthKit {
            bullets.append("• Unlinked Calendar or Health data")
        } else {
            bullets.append("• Unlinked Apple Calendar or Reminders data")
        }
        bullets.append("• On-device local widgets & templates")
        return bullets.joined(separator: "\n")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("AI Widget Maker is engineered with strict client-side privacy controls. Review how your widget data and prompts are handled below.")
                        .font(.system(size: 14)).foregroundStyle(.secondary)
                    card(title: "Widget AI (Credits)", badge: ("Cloud", "blue"),
                         body: "Your widget prompts and generated layouts are processed by Widget AI and may be cached or logged anonymously to make responses faster and improve widget quality. Personal Calendar/Reminders data and your own API keys are never stored.")
                    card(title: "Your Own API Key", badge: ("Secure", "green"),
                         body: FeatureFlags.customLocalLLM
                            ? "Prompts go directly from your iPhone to your chosen provider (Anthropic, OpenAI, Google, or local server) using your saved key."
                            : "Prompts go directly from your iPhone to your chosen provider (Anthropic, OpenAI, or Google) using your saved key.")
                    card(title: "Never Sent Without Consent", badge: nil,
                         body: neverSentBody)
                    Button("I Understand & Continue") {
                        coordinator.acceptConsent()
                        dismiss()
                    }.primaryButtonStyle()
                    Button("Stay Offline (Templates Only)") {
                        coordinator.stayOffline()
                        dismiss()
                    }
                        .secondaryButtonStyle()
                    Text("You can review or change this preference anytime in Settings.")
                        .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .padding(16)
            }
            .navigationTitle("AI Data & Privacy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }

    private func card(title: String, badge: (String, String)?, body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.system(size: 16, weight: .bold))
                Spacer()
                if let badge { PillBadge(text: badge.0, tone: badge.1) }
            }
            if body.contains("•") {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(body.components(separatedBy: "\n"), id: \.self) { line in
                        HStack(alignment: .top, spacing: 6) {
                            Text("•").font(.system(size: 14)).foregroundStyle(.secondary)
                            Text(line.replacingOccurrences(of: "• ", with: "")).font(.system(size: 14)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                Text(body).font(.system(size: 14)).foregroundStyle(.secondary)
            }
        }
        .padding(14).groupedCard()
    }
}

// MARK: - Canvas Previews
#Preview("AI Consent") {
    AIConsentSheet()
        .environment(PreviewSupport.make())
}

