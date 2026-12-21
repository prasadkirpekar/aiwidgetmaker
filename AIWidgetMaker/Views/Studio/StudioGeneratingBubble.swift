import SwiftUI

// LLD §9.2C — Live multi-phase AI + JSON widget build progress bubble.
struct StudioGeneratingBubble: View {
    var step: Int
    var modelLabel: String = ""
    var detail: String = ""
    @State private var pulse = false

    private let steps = [
        "Understanding your idea…",
        "Designing your widget…",
        "Finishing your preview…",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Building your widget…")
                    .font(.system(size: 14, weight: .bold))
                Spacer()
                if !modelLabel.isEmpty {
                    PillBadge(text: modelLabel, tone: "blue")
                }
            }

            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 7) {
                ForEach(Array(steps.enumerated()), id: \.offset) { idx, label in
                    HStack(spacing: 10) {
                        Group {
                            if idx < step {
                                Image(systemName: "checkmark.circle.fill")
                            } else if idx == step {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(Color(hex: 0x2563EB))
                            } else {
                                Image(systemName: "circle")
                            }
                        }
                        .frame(width: 16, height: 16)
                        Text(label)
                    }
                    .font(.system(size: 13, weight: idx <= step ? .semibold : .regular))
                    .foregroundStyle(idx < step ? Color(hex: 0x16A34A) : (idx == step ? Color(hex: 0x2563EB) : Color.secondary))
                }
            }

            RoundedRectangle(cornerRadius: 14)
                .fill(Color.secondary.opacity(pulse ? 0.16 : 0.08))
                .frame(height: 64)
                .overlay(
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.secondary.opacity(0.18))
                            .frame(width: 36, height: 36)
                        VStack(alignment: .leading, spacing: 6) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.secondary.opacity(0.22))
                                .frame(width: 120, height: 10)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.secondary.opacity(0.15))
                                .frame(width: 180, height: 8)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                )
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .groupedCard()
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

#Preview("Studio Generating") {
    VStack(spacing: 12) {
        StudioGeneratingBubble(step: 0, modelLabel: "Widget AI", detail: "Designing with Widget AI…")
        StudioGeneratingBubble(step: 1, modelLabel: "Widget AI", detail: "Putting your widget together…")
    }
    .padding(16)
    .background(Color(uiColor: .systemGroupedBackground))
}
