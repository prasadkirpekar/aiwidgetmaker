import SwiftUI
import SharedKit

// LLD §9.2G.3 — Usage & Credits ledger: 7-day efficiency chart, usage by widget, activity.
struct UsageLedgerView: View {
    @Environment(AppCoordinator.self) private var coordinator

    private var filtered: [LedgerEntry] {
        coordinator.ledger.filter { e in
            switch coordinator.ledgerFilter {
            case "grants": return e.delta > 0
            case "spends": return e.delta <= 0
            default: return true
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(coordinator.credits) Credits Left").font(.system(size: 30, weight: .heavy))
                        Text("\(CreditCost.starterGrant) free starter credits included · Never expire").font(.system(size: 14)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Top Up") { coordinator.activeSheet = .paywall }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x2563EB)))
                }
                .padding(14).groupedCard()

                SectionLabel(text: "Recent Activity")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach([("all", "All"), ("spends", "Widget Activity"), ("grants", "Purchases & Bonuses")], id: \.0) { f in
                            ChipButton(title: f.1, isActive: coordinator.ledgerFilter == f.0) { coordinator.ledgerFilter = f.0 }
                        }
                    }
                }
                .trailingFade()
                VStack(spacing: 0) {
                    if filtered.isEmpty {
                        Text("No activity in this filter yet.").font(.system(size: 14)).foregroundStyle(.secondary).padding(18)
                    }
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { idx, entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.title).font(.system(size: 16, weight: .medium))
                                Text(entry.meta).font(.system(size: 13)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            PillBadge(text: entry.delta == 0 ? "Own Key" : "\(entry.delta > 0 ? "+" : "")\(entry.delta) \(abs(entry.delta) == 1 ? "credit" : "credits")",
                                      tone: entry.delta > 0 ? "green" : (entry.delta == 0 ? "blue" : "muted"))
                        }
                        .padding(.horizontal, 14).frame(minHeight: 52)
                        if idx < filtered.count - 1 { Divider().padding(.leading, 14) }
                    }
                }.groupedCard()
            }
            .padding(16)
            .readableContentWidth(680)
        }
        .navigationTitle("Usage & Credits")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Top Up") { coordinator.activeSheet = .paywall }
            }
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }
}

// MARK: - Canvas Previews
#Preview("Usage & Credits") {
    NavigationStack {
        UsageLedgerView()
    }
    .environment(PreviewSupport.make())
}

