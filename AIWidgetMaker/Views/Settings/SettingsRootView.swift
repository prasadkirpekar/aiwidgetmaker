import SwiftUI
import SharedKit

struct SettingsRootView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme
    @State private var confirmReset = false
    @State private var confirmDeleteAccount = false

    private var cardStrokeColor: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05)
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var connectedSourcesCount: Int {
        coordinator.nativeSources.filter(\.enabled).count
            + (FeatureFlags.remoteDataSourcesAndMCP ? coordinator.remoteEndpoints.filter(\.enabled).count : 0)
    }

    private var aiProviderSummary: String {
        if coordinator.mode == .credits {
            return "Widget AI"
        }
        return coordinator.activeProviderWithKey()?.providerId.displayName ?? "Own API Key"
    }

    private var aiPrivacyStatus: String {
        if coordinator.aiConsentAccepted { return "Accepted" }
        if coordinator.aiOfflineOnly { return "Offline" }
        return "Review"
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    accountHeroCard
                    preferencesSection
                    helpLegalSection
                    accountResetSection
                    Text("AI Widget Maker · Version \(appVersion)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 2)
                    Color.clear.frame(height: 1).id("scroll-bottom")
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 28)
                .readableContentWidth(680)
            }
            .debugScrollOnAppear(coordinator: coordinator, proxy: proxy)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .alert("Reset App Data?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { coordinator.resetAppData() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Clear all widgets and restore default settings and theme.")
        }
        .alert("Delete Widget AI Account?", isPresented: $confirmDeleteAccount) {
            Button("Delete Account", role: .destructive) {
                Task { await coordinator.deleteWidgetAIAccount() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes your Widget AI account and remaining credit balance on our server. Your local widgets stay on this device.")
        }
    }

    @ViewBuilder
    private var accountHeroCard: some View {
        if coordinator.mode == .byok || !coordinator.remoteConfig.hostedAIEnabled {
            HStack(spacing: 12) {
                Image(systemName: "key.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x2563EB))
                    .frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Using Own API Key")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text(
                        coordinator.activeProviderWithKey().map { $0.providerId.displayName }
                            ?? "No key added yet"
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
                Spacer(minLength: 8)
                Button("Change") {
                    coordinator.path.append(.aiProvider)
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(hex: 0x2563EB))
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
                .background(Capsule().fill(Color(hex: 0x2563EB).opacity(0.12)))
                .buttonStyle(.plain)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .settingsRootCard(stroke: cardStrokeColor)
        } else if !coordinator.isSignedInWithApple {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.primary)
                        Text("Widget AI")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Color.primary)
                    }
                    Text("Sign in to claim \(CreditCost.starterGrant) free credits & sync across devices")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }

                Button {
                    coordinator.activeSheet = .appleSignIn(resumePaywall: false)
                } label: {
                    Label("Continue with Apple", systemImage: "apple.logo")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(colorScheme == .dark ? Color.white : Color.black)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .settingsRootCard(stroke: cardStrokeColor)
        } else {
            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(coordinator.credits) \(coordinator.credits == 1 ? "credit" : "credits")")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Text("Signed in · Never expire")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if coordinator.remoteConfig.hostedAISalesEnabled {
                        Button("Buy Credits") {
                            coordinator.activeSheet = .paywall
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 38)
                        .background(Capsule().fill(Color(hex: 0x2563EB)))
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)

                Divider().padding(.leading, 16)

                Button {
                    coordinator.path.append(.ledger)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "list.bullet.rectangle")
                            .font(.system(size: 16))
                            .foregroundStyle(Color.primary)
                            .frame(width: 22, height: 22)
                        Text("Usage & History")
                            .font(.system(size: 16))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                }
                .buttonStyle(PressableRowStyle())
            }
            .settingsRootCard(stroke: cardStrokeColor)
        }
    }

    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Preferences")
            VStack(spacing: 0) {
                Menu {
                    ForEach(AppearanceMode.allCases, id: \.self) { option in
                        Button {
                            coordinator.appearance = option
                        } label: {
                            if coordinator.appearance == option {
                                Label(option.label, systemImage: "checkmark")
                            } else {
                                Text(option.label)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "sun.max")
                            .font(.system(size: 17))
                            .foregroundStyle(Color.primary)
                            .frame(width: 22, height: 22)
                        Text("Appearance")
                            .font(.system(size: 16))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        HStack(spacing: 4) {
                            Text(coordinator.appearance.label)
                                .font(.system(size: 14))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 48)

                navRow(
                    icon: "link",
                    title: "Data Sources",
                    trailing: "\(connectedSourcesCount) connected"
                ) {
                    coordinator.path.append(.dataSources)
                }

                Divider().padding(.leading, 48)

                navRow(
                    icon: "sparkles",
                    title: "AI Provider",
                    trailing: aiProviderSummary
                ) {
                    coordinator.path.append(.aiProvider)
                }
            }
            .settingsRootCard(stroke: cardStrokeColor)
        }
    }

    private var helpLegalSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Help & Legal")
            VStack(spacing: 0) {
                navRow(icon: "plus.square", title: "How to Add Widgets") {
                    let targetId = coordinator.draftWidgetId ?? coordinator.widgets.first?.id ?? "w-meeting"
                    coordinator.activeSheet = .addToHome(widgetId: targetId)
                }
                Divider().padding(.leading, 48)
                navRow(icon: "shield", title: "AI Privacy & Disclosure", trailing: aiPrivacyStatus) {
                    coordinator.activeSheet = .consent
                }
                Divider().padding(.leading, 48)
                externalLinkRow(icon: "questionmark.circle", title: "Support & FAQ", urlString: "https://aiwidgetmaker.app/support/")
                Divider().padding(.leading, 48)
                externalLinkRow(icon: "hand.raised", title: "Privacy Policy", urlString: "https://aiwidgetmaker.app/privacy/")
                Divider().padding(.leading, 48)
                externalLinkRow(icon: "doc.text", title: "Terms of Service", urlString: "https://aiwidgetmaker.app/terms/")
            }
            .settingsRootCard(stroke: cardStrokeColor)
        }
    }

    @ViewBuilder
    private var accountResetSection: some View {
        if coordinator.isSignedInWithApple {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "Account")
                VStack(spacing: 0) {
                    actionTextRow(title: "Sign Out", color: Color.primary) {
                        coordinator.signOutWidgetAI()
                    }
                    Divider().padding(.leading, 16)
                    actionTextRow(title: "Delete Account", color: Color(hex: 0xDC2626)) {
                        confirmDeleteAccount = true
                    }
                    Divider().padding(.leading, 16)
                    actionTextRow(title: "Reset App Data", color: Color(hex: 0xDC2626)) {
                        confirmReset = true
                    }
                }
                .settingsRootCard(stroke: cardStrokeColor)
            }
        } else {
            Button {
                confirmReset = true
            } label: {
                Text("Reset App Data")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color(hex: 0xDC2626))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableRowStyle())
            .settingsRootCard(stroke: cardStrokeColor)
        }
    }

    private func navRow(
        icon: String,
        title: String,
        trailing: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundStyle(Color.primary)
                    .frame(width: 22, height: 22)
                Text(title)
                    .font(.system(size: 16))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 8)
                if let trailing {
                    Text(trailing)
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
        }
        .buttonStyle(PressableRowStyle())
    }

    private func externalLinkRow(icon: String, title: String, urlString: String) -> some View {
        Link(destination: URL(string: urlString)!) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundStyle(Color.primary)
                    .frame(width: 22, height: 22)
                Text(title)
                    .font(.system(size: 16))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
        }
        .buttonStyle(PressableRowStyle())
    }

    private func actionTextRow(title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.horizontal, 16)
        }
        .buttonStyle(PressableRowStyle())
    }
}

private extension View {
    func settingsRootCard(stroke: Color) -> some View {
        background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(stroke, lineWidth: 0.5))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Canvas Previews
#Preview("Settings — Signed Out") {
    NavigationStack {
        SettingsRootView()
    }
    .environment(PreviewSupport.make {
        $0.mode = .credits
        $0.isSignedInWithApple = false
    })
}

#Preview("Settings — Signed In") {
    NavigationStack {
        SettingsRootView()
    }
    .environment(PreviewSupport.make {
        $0.mode = .credits
        $0.isSignedInWithApple = true
        $0.credits = 5
    })
}

#Preview("Settings — Own API Key") {
    NavigationStack {
        SettingsRootView()
    }
    .environment(PreviewSupport.make { $0.mode = .byok })
}

#Preview("Settings — Dark") {
    NavigationStack {
        SettingsRootView()
    }
    .environment(PreviewSupport.make(appearance: .dark) {
        $0.mode = .credits
        $0.isSignedInWithApple = true
        $0.credits = 5
    })
    .preferredColorScheme(.dark)
}
