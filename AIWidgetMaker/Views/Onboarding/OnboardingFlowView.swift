import SwiftUI
import SharedKit

// 4-step onboarding: Sentence -> Interactive Play -> Customize -> Starter Vibe.
// ZERO mention of credits/BYOK/API keys/external connectors anywhere.
struct OnboardingFlowView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    @State private var obCustomTheme: WidgetSurfaceTheme = .cobalt
    @State private var obCustomFont: FontDesignToken = .rounded
    @State private var obCustomSize: WidgetFamilySize = .medium
    @State private var obTriedCustomize = false

    private let customThemes: [(theme: WidgetSurfaceTheme, label: String)] = [
        (.cobalt, "Cobalt"),
        (.emerald, "Emerald"),
        (.obsidian, "Obsidian"),
        (.berry, "Berry"),
        (.lime, "Lime"),
        (.cream, "Cream"),
    ]
    private let customFonts: [FontDesignToken] = [.system, .rounded, .serif, .monospaced]
    private let customSizes: [(size: WidgetFamilySize, label: String)] = [
        (.small, "Small"),
        (.medium, "Medium"),
        (.large, "Large"),
    ]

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
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch coordinator.obStep {
                    case 0: stepHero
                    case 1: stepPlayground
                    case 2: stepCustomize
                    default: stepVibe
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 20)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            footer
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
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
                ForEach(0..<4, id: \.self) { i in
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
            HStack(spacing: 6) {
                ForEach(["140+ Templates", "S / M / L & Lock", "Custom Styles"], id: \.self) { item in
                    Text(item)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().fill(Color.secondary.opacity(0.11)))
                }
            }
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

    private var customizedDemoSpec: WidgetSpec {
        var s = spec("w-water")
        s.surfaceTheme = obCustomTheme
        s.backgroundGradientTo = nil
        s.fontDesign = obCustomFont
        s.preferredFamily = obCustomSize
        return s
    }

    private var stepCustomize: some View {
        VStack(alignment: .leading, spacing: 14) {
            PillBadge(text: "Live Customize", tone: "blue")
            Text("Make every pixel\nfeel like yours.").font(.system(size: 31, weight: .heavy)).tracking(-0.6)
                .fixedSize(horizontal: false, vertical: true)
            Text("Switch widget sizes, colors, and typography anytime with a live preview before adding to your Home Screen.")
                .font(.system(size: 16)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ScaledWidgetPreview(
                spec: customizedDemoSpec,
                snapshot: snap("w-water", cups: coordinator.obDemoCups),
                family: obCustomSize,
                maxHeight: 210
            )
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .center)
            .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Size").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        ForEach(customSizes, id: \.size) { item in
                            ChipButton(title: item.label, isActive: obCustomSize == item.size) {
                                withAnimation(.snappy(duration: 0.22)) {
                                    obCustomSize = item.size
                                    obTriedCustomize = true
                                }
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Theme").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        ForEach(customThemes, id: \.theme) { item in
                            let bg = BrandSurface.colors(theme: item.theme, dark: colorScheme == .dark, tinted: false).background
                            let isSel = obCustomTheme == item.theme
                            Button {
                                withAnimation(.snappy(duration: 0.2)) {
                                    obCustomTheme = item.theme
                                    obTriedCustomize = true
                                }
                            } label: {
                                Circle()
                                    .fill(bg)
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.primary.opacity(isSel ? 0.85 : 0.16), lineWidth: isSel ? 2.5 : 1)
                                            .padding(isSel ? -3 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(item.label)
                        }
                        Spacer(minLength: 0)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Font").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        ForEach(customFonts, id: \.self) { font in
                            ChipButton(title: font.displayName, isActive: obCustomFont == font) {
                                withAnimation(.snappy(duration: 0.2)) {
                                    obCustomFont = font
                                    obTriedCustomize = true
                                }
                            }
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .groupedCard()

            HStack(spacing: 6) {
                Image(systemName: obTriedCustomize ? "checkmark.circle.fill" : "paintbrush")
                Text(obTriedCustomize ? "Every tweak updates your live preview" : "Try a size, theme color, or font above")
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(obTriedCustomize ? Color(hex: 0x16A34A) : Color.secondary)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(Capsule().fill(obTriedCustomize ? Color(hex: 0x16A34A).opacity(0.14) : Color.secondary.opacity(0.12)))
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
            if coordinator.obStep == 3 {
                Button("Start Building") {
                    let p = vibes.first(where: { $0.key == coordinator.obVibe })?.prompt
                    coordinator.finishOnboarding(vibePrompt: p)
                }
                .primaryButtonStyle()
                Button("Browse 140+ Templates") {
                    coordinator.finishOnboarding(vibePrompt: nil, openTemplates: true)
                }
                .secondaryButtonStyle()
                Button("Start blank") {
                    coordinator.finishOnboarding(vibePrompt: nil)
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(minHeight: 32)
            } else {
                Button("Continue") { coordinator.obStep = min(3, coordinator.obStep + 1) }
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
#Preview("Onboarding 3 — Customize") {
    OnboardingFlowView()
        .environment(PreviewSupport.make { $0.onboarded = false; $0.obStep = 2 })
}
#Preview("Onboarding 4 — Vibe") {
    OnboardingFlowView()
        .environment(PreviewSupport.make { $0.onboarded = false; $0.obStep = 3 })
}

