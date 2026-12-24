import SwiftUI
import SharedKit

struct StudioEmptyStateView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @State private var showImportAlert = false
    @State private var importLinkInput = ""

    private var isHostedPausedWithoutKey: Bool {
        !coordinator.remoteConfig.hostedAIEnabled && !coordinator.hasConnectedBYOK()
    }

    var body: some View {
        VStack(spacing: 14) {
            triptych
            VStack(spacing: 6) {
                Text("What widget should we build?")
                    .font(.system(size: 26, weight: .heavy))
                    .multilineTextAlignment(.center)
                Text(
                    isHostedPausedWithoutKey
                        ? "Import a link from your assistant or connect an API key below."
                        : "Describe any widget you want — live, fast, and interactive."
                )
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            if !isHostedPausedWithoutKey {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    starter(dot: Color(hex: 0x1D4ED8), title: "Morning meeting brief", sub: "Next calendar event, countdown & Join",
                            prompt: "Morning meeting brief with countdown and Join button")
                    starter(dot: Color(hex: 0x9F1239), title: "Launch countdown",
                            sub: "Days left + tappable checklist",
                            prompt: "Launch countdown to Jan 14 with QA, Pricing page, and Press kit checklist")
                    if FeatureFlags.locationWeather {
                        starter(dot: Color(hex: 0x16A34A), title: "Today's weather", sub: "Temperature, rain & best time to go out",
                                prompt: "Show today's weather and the best time to go for a walk")
                    } else {
                        starter(dot: Color(hex: 0x16A34A), title: "Pickleball scoreboard", sub: "Wins, Losses & one-tap Undo",
                                prompt: "Build a pickleball scoreboard with Wins, Losses & Undo")
                    }
                    starter(dot: Color(hex: 0x2563EB), title: "Daily hydration ring",
                            sub: "One-tap 8-cup tracker",
                            prompt: "Daily hydration water ring with 8-cup tap tracker")
                }
            }

            Button {
                if let clip = UIPasteboard.general.string,
                   AppCoordinator.parseImportID(fromUserInput: clip) != nil {
                    importLinkInput = clip.trimmingCharacters(in: .whitespacesAndNewlines)
                } else {
                    importLinkInput = ""
                }
                showImportAlert = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "link.badge.plus")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x2563EB))
                    Text("Paste link")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 20)
                .frame(minHeight: 40)
                .frame(minWidth: 168)
                .background(Capsule().fill(Color(uiColor: .secondarySystemGroupedBackground)))
                .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(coordinator.generating)
            .padding(.top, 2)
            .accessibilityLabel("Paste link from ChatGPT or Claude")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
        .alert("Import Shared Widget", isPresented: $showImportAlert) {
            TextField("Paste widget link", text: $importLinkInput)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Import") {
                let raw = importLinkInput
                importLinkInput = ""
                coordinator.importWidgetFromUserInput(raw)
            }
            Button("Cancel", role: .cancel) {
                importLinkInput = ""
            }
        } message: {
            Text("Paste the link ChatGPT or Claude gave you to open it in Studio.")
        }
    }

    private func starter(dot: Color, title: String, sub: String, prompt: String) -> some View {
        Button { coordinator.submitStudioPrompt(prompt) } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    Circle().fill(dot).frame(width: 9, height: 9)
                    Text(title).font(.system(size: 15, weight: .bold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(sub).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(13).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color(uiColor: .secondarySystemGroupedBackground)))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.primary.opacity(0.07), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(coordinator.generating)
    }

    private var triptych: some View {
        ZStack {
            triptychCard(title: "Launch", big: "31 days", sub: "2 tasks left", bg: BrandSurface.berry, fg: .white)
                .rotationEffect(.degrees(-7)).offset(x: -112, y: 14)
            triptychCard(title: "Pickleball", big: "4 : 2", sub: "67% won", bg: BrandSurface.lime, fg: BrandSurface.limeInk, trailing: true)
                .rotationEffect(.degrees(7)).offset(x: 112, y: 14)
            triptychCard(title: "In 24m", big: "Budget review", sub: "Cedar + video", bg: BrandSurface.cobalt, fg: .white, join: true)
                .zIndex(1)
        }
        .frame(height: 112)
    }

    private func triptychCard(title: String, big: String, sub: String, bg: Color, fg: Color, join: Bool = false, trailing: Bool = false) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 3) {
            HStack {
                if trailing { Spacer(minLength: 0) }
                Text(title).font(.system(size: 12, weight: .bold)).opacity(0.88).lineLimit(1)
                if !trailing { Spacer(minLength: 0) }
                if join { Text("Join").font(.system(size: 12, weight: .bold)).padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(.white)).foregroundStyle(BrandSurface.cobalt) }
            }
            Text(big).font(.system(size: 18, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.75)
            Text(sub).font(.system(size: 12)).opacity(0.85).lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: join ? 140 : 112, height: join ? 94 : 84, alignment: trailing ? .trailing : .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(bg)).foregroundStyle(fg)
        .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
    }
}
