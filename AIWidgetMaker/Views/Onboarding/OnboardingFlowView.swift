import SwiftUI
import SharedKit

// LLD §9.2A — 3-step onboarding. ZERO mention of credits/BYOK/API keys anywhere.
struct OnboardingFlowView: View {
    @Environment(AppCoordinator.self) private var coordinator

    private var vibes: [(key: String, title: String, sub: String, dot: Color, prompt: String)] {
        var list: [(key: String, title: String, sub: String, dot: Color, prompt: String)] = [
            ("meetings", "Daily Meetings", "Calendar countdown & one-tap Join", Color(hex: 0x1D4ED8), "Show my next calendar meeting with a countdown, key prep notes, and a Join button"),
            ("goals", "Goals & Countdowns", "Milestones & tappable checklists", Color(hex: 0x9F1239), "Launch countdown to Jan 14 with QA, Pricing page, and Press kit checklist"),
            ("habits", "Habits & Scores", "Hydration rings & daily habits", Color(hex: 0x16A34A), "Daily hydration water ring with an interactive 8-cup tap tracker"),
        ]
        if FeatureFlags.locationWeather {
            list.append(("weather", "Weather & Outdoors", "Forecast & best time to go out", Color(hex: 0x2563EB), "Show today's weather with temperature, wind and the best time for a walk"))
        } else {
            list.append(("scores", "Scores & Trackers", "Live match counters & streaks", Color(hex: 0x2563EB), "Build a pickleball scoreboard with Wins, Losses & Undo"))
        }
        return list
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        switch coordinator.obStep {
                        case 0: stepHero
                        case 1: stepPlayground
                        default: stepVibe
                        }
                    }
                    .padding(.horizontal, 18).padding(.vertical, 14)
                    .frame(maxWidth: 560, alignment: .leading)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .center)
                }
            }
            footer
                .padding(.horizontal, 18).padding(.bottom, 20)
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }

    private var topBar: some View {
        HStack {
            if coordinator.obStep > 0 {
                Button { coordinator.obStep = max(0, coordinator.obStep - 1) } label: {
                    HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("Back") }
                        .frame(minHeight: 44)
                }
            } else {
                Color.clear.frame(width: 68, height: 44)
            }
            Spacer()
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule().fill(i == coordinator.obStep ? Color(hex: 0x2563EB) : (i < coordinator.obStep ? Color(hex: 0x2563EB).opacity(0.35) : Color.secondary.opacity(0.3)))
                        .frame(width: i == coordinator.obStep ? 24 : 7, height: 7)
                }
            }
            Spacer()
            Button("Skip") { coordinator.finishOnboarding(vibePrompt: nil) }
                .frame(minWidth: 44, minHeight: 44)
        }
        .padding(.horizontal, 12)
    }

    private func spec(_ id: String) -> WidgetSpec {
        SeedTemplates.canonical.first(where: { $0.id == id }) ?? SeedTemplates.canonical[0]
    }
    private func snap(_ id: String, cups: Int? = nil, taskDone: Bool? = nil) -> WidgetSnapshot {
        var s = SeedTemplates.canonicalSnapshot(for: spec(id))
        if let cups { s.numbers["cups"] = Double(cups); SnapshotMutator.refreshDerivedLabels(&s) }
        if let taskDone, var tasks = s.checklists["tasks"], tasks.indices.contains(1) {
            tasks[1].done = taskDone
            s.checklists["tasks"] = tasks
            SnapshotMutator.refreshDerivedLabels(&s)
        }
        return s
    }

    private var heroes: [(label: String, id: String, prompt: String)] {
        [("Meeting", "w-meeting", "\"Show my next meeting with prep bullets and a Join button\""),
         ("Countdown", "w-launch", "\"Count down to Jan 14 launch with a 3-item checklist\""),
         ("Scoreboard", "w-pickleball", "\"Build a pickleball scoreboard with Wins, Losses & Undo\"")]
    }

    private var stepHero: some View {
        let hero = heroes[coordinator.obHeroIdx % heroes.count]
        return VStack(alignment: .leading, spacing: 14) {
            PillBadge(text: "AI Widget Maker", tone: "blue")
            Text("Widgets made from\na single sentence.").font(.system(size: 31, weight: .heavy)).tracking(-0.6)
                .fixedSize(horizontal: false, vertical: true)
            Text("Describe what you want to glance at — AI designs a native iPhone Home Screen widget in seconds.")
                .font(.system(size: 16)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                ForEach(Array(heroes.enumerated()), id: \.offset) { i, h in
                    ChipButton(title: h.label, isActive: coordinator.obHeroIdx % heroes.count == i) { coordinator.obHeroIdx = i }
                }
            }
            DeclarativeWidgetView(spec: spec(hero.id), snapshot: snap(hero.id))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.secondary.opacity(0.18), lineWidth: 1))
                .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
            HStack(alignment: .top, spacing: 10) {
                PillBadge(text: "Prompt", tone: "blue")
                Text(hero.prompt).font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading).groupedCard()
        }
    }

    private var stepPlayground: some View {
        VStack(alignment: .leading, spacing: 14) {
            PillBadge(text: "Interactive Widgets", tone: "green")
            Text("Tap right from your\nHome Screen.").font(.system(size: 31, weight: .heavy)).tracking(-0.6)
                .fixedSize(horizontal: false, vertical: true)
            Text("Log hydration, check off milestones, or tally scores directly inside the widget without opening an app.")
                .font(.system(size: 16)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            DeclarativeWidgetView(spec: spec("w-water"), snapshot: snap("w-water", cups: coordinator.obDemoCups)) { action in
                if case .incrementCounter = action {
                    coordinator.obDemoCups = coordinator.obDemoCups >= 8 ? 5 : coordinator.obDemoCups + 1
                    coordinator.obTriedInteractive = true
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.secondary.opacity(0.18), lineWidth: 1))
            .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
            DeclarativeWidgetView(spec: spec("w-launch"), snapshot: snap("w-launch", taskDone: coordinator.obDemoTaskDone)) { action in
                if case .toggleChecklistItem = action {
                    coordinator.obDemoTaskDone.toggle()
                    coordinator.obTriedInteractive = true
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.secondary.opacity(0.18), lineWidth: 1))
            .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
            HStack(spacing: 6) {
                Image(systemName: coordinator.obTriedInteractive ? "checkmark.circle.fill" : "hand.tap")
                Text(coordinator.obTriedInteractive ? "Instant on-device update!" : "Try tapping +1 or Pricing page above")
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(coordinator.obTriedInteractive ? Color(hex: 0x16A34A) : Color.secondary)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(Capsule().fill(coordinator.obTriedInteractive ? Color(hex: 0x16A34A).opacity(0.14) : Color.secondary.opacity(0.12)))
            .frame(maxWidth: .infinity)
        }
    }

    private var stepVibe: some View {
        let selected = vibes.first(where: { $0.key == coordinator.obVibe }) ?? vibes[0]
        return VStack(alignment: .leading, spacing: 14) {
            PillBadge(text: "Ready in seconds", tone: "blue")
            Text("What do you want to\nbuild first?").font(.system(size: 31, weight: .heavy)).tracking(-0.6)
                .fixedSize(horizontal: false, vertical: true)
            Text("Pick a starting idea for your studio, or jump straight into a blank canvas.")
                .font(.system(size: 16)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(vibes, id: \.key) { v in
                    let isSel = coordinator.obVibe == v.key
                    Button { coordinator.obVibe = v.key } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Circle().fill(v.dot).frame(width: 9, height: 9)
                                Spacer()
                                if isSel { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(hex: 0x2563EB)) }
                            }
                            .frame(height: 20)
                            Text(v.title).font(.system(size: 15, weight: .bold))
                                .fixedSize(horizontal: false, vertical: true)
                            Text(v.sub).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(13).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color(uiColor: .secondarySystemBackground)))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(isSel ? Color(hex: 0x2563EB) : Color.secondary.opacity(0.2), lineWidth: isSel ? 2 : 1))
                        .contentShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack(alignment: .top, spacing: 10) {
                PillBadge(text: "Starter", tone: "blue")
                Text("\"\(selected.prompt)\"").font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading).groupedCard()
        }
    }

    @ViewBuilder
    private var footer: some View {
        VStack(spacing: 10) {
            if coordinator.obStep == 2 {
                Button("Start Building") {
                    let p = vibes.first(where: { $0.key == coordinator.obVibe })?.prompt
                    coordinator.finishOnboarding(vibePrompt: p)
                }
                .primaryButtonStyle()
                Button("Start with Blank Canvas") { coordinator.finishOnboarding(vibePrompt: nil) }
                    .secondaryButtonStyle()
            } else {
                Button("Continue") { coordinator.obStep = min(2, coordinator.obStep + 1) }
                    .primaryButtonStyle()
            }
        }
    }
}

extension View {
    func primaryButtonStyle() -> some View {
        buttonStyle(PrimaryButtonStyle())
    }
    func secondaryButtonStyle() -> some View {
        buttonStyle(SecondaryButtonStyle())
    }
}
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 13).fill(Color(hex: 0x2563EB)).opacity(configuration.isPressed ? 0.85 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 13))
    }
}
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 16, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 13).fill(Color.secondary.opacity(configuration.isPressed ? 0.20 : 0.12)))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 13))
    }
}

// MARK: - Canvas Previews
#Preview("Onboarding 1 — Sentence") {
    OnboardingFlowView()
        .environment(PreviewSupport.make { $0.onboarded = false; $0.obStep = 0 })
}
#Preview("Onboarding 2 — Play") {
    OnboardingFlowView()
        .environment(PreviewSupport.make { $0.onboarded = false; $0.obStep = 1 })
}
#Preview("Onboarding 3 — Vibe") {
    OnboardingFlowView()
        .environment(PreviewSupport.make { $0.onboarded = false; $0.obStep = 2 })
}

