import SwiftUI
import SharedKit

// Unified Widget Studio (Widget Engine v2).
struct UnifiedStudioView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.openURL) private var openURL
    @FocusState private var focused: Bool

    private var draft: StudioWidget? { coordinator.draftWidgetId.flatMap { id in coordinator.widgets.first(where: { $0.id == id }) } }
    private var messages: [ChatMsg] { coordinator.currentStudioMessages() }
    private var hasMessages: Bool { !messages.isEmpty || coordinator.generating }
    private var showQuickSuggestions: Bool {
        draft != nil && !coordinator.generating && !messages.contains(where: { $0.role == "user" })
    }
    private var isHostedPausedWithoutKey: Bool {
        !coordinator.remoteConfig.hostedAIEnabled && !coordinator.hasConnectedBYOK()
    }

    var body: some View {
        @Bindable var c = coordinator
        VStack(spacing: 0) {
            header
            remoteConfigBanner
            if let w = draft {
                pinnedPreviewStage(w)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if !hasMessages && draft == nil {
                            emptyState
                        } else {
                            ForEach(messages) { msg in messageRow(msg).id(msg.id) }
                            if showQuickSuggestions {
                                quickSuggestionsSection
                            }
                            if coordinator.generating {
                                if draft != nil {
                                    HStack(spacing: 8) {
                                        ProgressView()
                                            .controlSize(.small)
                                        Text(coordinator.generatingDetail.isEmpty ? "Updating with \(activeModelBadge)…" : coordinator.generatingDetail)
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 6)
                                    .id("gen")
                                } else {
                                    StudioGeneratingBubble(
                                        step: coordinator.genStep,
                                        modelLabel: activeModelBadge,
                                        detail: coordinator.generatingDetail
                                    )
                                    .id("gen")
                                }
                            }
                            if FeatureFlags.remoteDataSourcesAndMCP && coordinator.pendingEscalation { EditAccessEscalationCard() }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                    .readableContentWidth(700)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
                .onChange(of: coordinator.generating) { _, g in
                    if g { withAnimation { proxy.scrollTo("gen", anchor: .bottom) } }
                }
                .onChange(of: coordinator.genStep) { _, _ in
                    if coordinator.generating { withAnimation { proxy.scrollTo("gen", anchor: .bottom) } }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if isHostedPausedWithoutKey {
                        pausedByokMcpDock
                    } else {
                        dock
                    }
                }
            }
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private var remoteConfigBanner: some View {
        if let banner = coordinator.remoteConfig.banner,
           banner.id != coordinator.dismissedBannerId {
            let isWarning = banner.tone == "warning"
            let tint = isWarning ? Color(hex: 0xD97706) : Color(hex: 0x2563EB)
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isWarning ? "exclamationmark.triangle.fill" : "info.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(banner.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Color.primary)
                    Text(banner.message)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let label = banner.ctaLabel, !label.isEmpty {
                        Button(label) {
                            handleBannerAction(banner.ctaAction)
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(tint)
                        .padding(.top, 2)
                        .buttonStyle(.plain)
                    }
                }
                Spacer(minLength: 4)
                Button {
                    coordinator.dismissedBannerId = banner.id
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss notice")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tint.opacity(0.10)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(tint.opacity(0.22), lineWidth: 0.5))
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .readableContentWidth(700)
        } else if isHostedPausedWithoutKey && coordinator.remoteConfig.showPausedBanner {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(hex: 0xD97706))
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Hosted Widget AI is paused")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Color.primary)
                    Text("Templates and saved widgets keep working. Connect a key or use ChatGPT, Claude, or Gemini.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xD97706).opacity(0.12)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0xD97706).opacity(0.35), lineWidth: 0.7))
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .readableContentWidth(700)
        }
    }

    private func handleBannerAction(_ action: String?) {
        switch action {
        case "byok", "mcp":
            coordinator.activeView = .settings
            coordinator.settingsPath = [.aiProvider]
        case "support":
            if let url = URL(string: coordinator.remoteConfig.supportUrl) { openURL(url) }
        case "update":
            if let url = URL(string: "https://apps.apple.com/app/id6847517404") { openURL(url) }
        default:
            break
        }
    }

    private func pinnedPreviewStage(_ w: StudioWidget) -> some View {
        let family = w.spec.family
        let maxHeight: CGFloat = family == .large ? (focused ? 195 : (horizontalSizeClass == .regular ? 320 : 270)) : (focused ? 155 : (horizontalSizeClass == .regular ? 225 : 195))
        return VStack(spacing: 8) {
            ZStack {
                WidgetCardView(
                    widget: w,
                    size: family,
                    surface: .default,
                    showMeta: false,
                    constrainToWidgetFrame: true,
                    maxPreviewHeight: maxHeight
                )
                .opacity(coordinator.generating ? 0.42 : 1.0)
                .animation(.easeInOut(duration: 0.2), value: w.spec)
                .animation(.easeInOut(duration: 0.2), value: coordinator.generating)

                if coordinator.generating {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                        Text(coordinator.generatingDetail.isEmpty ? "Updating widget…" : coordinator.generatingDetail)
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1))
                }
            }

            if w.isLegacyFormat1 {
                Button {
                    Task { await coordinator.rebuildLegacyWidget(w.id) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                        Text("Upgrade for free to Widget Engine v2")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color(hex: 0x2563EB)))
                }
                .buttonStyle(.plain)
            } else if let notice = w.lastNotice, !notice.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color(hex: 0xD97706))
                        .padding(.top, 1)
                    Text(notice)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color(hex: 0xD97706).opacity(0.10)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.top, focused ? 2 : 6)
        .padding(.bottom, focused ? 4 : 8)
        .readableContentWidth(700)
    }

    private var header: some View {
        ZStack {
            HStack(spacing: 7) {
                if draft == nil {
                    Image(systemName: "sparkles").foregroundStyle(Color(hex: 0x2563EB))
                }
                Text(draft?.title ?? "Widget Studio")
                    .font(.system(size: 17, weight: .bold))
                    .lineLimit(1)
            }
            .padding(.horizontal, draft == nil ? 16 : 96)

            HStack(spacing: 2) {
                if draft != nil {
                    Button {
                        coordinator.newBlankStudio()
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 19, weight: .medium))
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("New Widget")
                }
                Spacer()
                if let draft {
                    if coordinator.canUndoSpecEdit(draft.id) && !coordinator.generating {
                        Button {
                            coordinator.undoLastSpecEdit(draft.id)
                        } label: {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 18, weight: .semibold))
                                .frame(minWidth: 40, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Undo last edit")
                    }
                    if !draft.isLegacyFormat1 {
                        Menu {
                            Button {
                                coordinator.copyWidgetForExternalAI(draft.id)
                            } label: {
                                Label("Edit with ChatGPT / Claude", systemImage: "sparkles")
                            }
                            Button {
                                coordinator.activeSheet = .addToHome(widgetId: draft.id)
                            } label: {
                                Label("Add to Home Screen", systemImage: "plus.square.on.square")
                            }
                            Button {
                                coordinator.duplicateWidget(draft.id)
                            } label: {
                                Label("Duplicate", systemImage: "doc.on.doc")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: 19))
                                .frame(minWidth: 36, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("More widget actions")
                        Button { coordinator.activeSheet = .widgetCustomizer(widgetId: draft.id) } label: {
                            Image(systemName: "paintbrush.pointed")
                                .font(.system(size: 20))
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Customize Style & Content")
                    }
                }
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 8)
    }

    private var emptyState: some View { StudioEmptyStateView() }

    private var activeModelBadge: String {
        if coordinator.mode == .byok, let p = coordinator.activeProviderWithKey() {
            return p.builderModel.isEmpty ? p.providerId.displayName : p.builderModel
        }
        return HostedCreditsAIClient().isConfigured ? "Widget AI" : "Offline"
    }

    @ViewBuilder
    private func messageRow(_ msg: ChatMsg) -> some View {
        if msg.role == "user" {
            HStack {
                Spacer(minLength: 60)
                Text(msg.text).font(.system(size: 15)).foregroundStyle(.white)
                    .padding(.horizontal, 14).padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0x2563EB)))
            }
        } else if msg.kind == "nocredits" {
            VStack(alignment: .leading, spacing: 10) {
                PillBadge(text: "No Credits Remaining", tone: "amber")
                Text(msg.text).font(.system(size: 15))
                HStack(spacing: 8) {
                    if coordinator.remoteConfig.hostedAISalesEnabled {
                        Button("Buy Credits") { coordinator.activeSheet = .paywall }
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 12).frame(minHeight: 44)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x2563EB)))
                        Button("Use own API key") {
                            coordinator.activeView = .settings
                            coordinator.settingsPath = [.aiProvider]
                        }
                        .font(.system(size: 14, weight: .semibold)).padding(.horizontal, 12).frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.12)))
                    } else {
                        Button("Use own API key") {
                            coordinator.activeView = .settings
                            coordinator.settingsPath = [.aiProvider]
                        }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x2563EB)))
                        Button("Open MCP links") {
                            coordinator.activeView = .settings
                            coordinator.settingsPath = [.aiProvider]
                        }
                        .font(.system(size: 14, weight: .semibold)).padding(.horizontal, 12).frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.12)))
                    }
                }
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading).groupedCard()
        } else if msg.kind == "notice" {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(Color(hex: 0xD97706))
                    .padding(.top, 2)
                Text(msg.text)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xD97706).opacity(0.10)))
        } else if msg.kind == "offline" {
            VStack(alignment: .leading, spacing: 10) {
                PillBadge(text: "Offline Mode", tone: "muted")
                Text(msg.text).font(.system(size: 15))
                HStack(spacing: 8) {
                    Button("Enable AI") { coordinator.activeSheet = .consent }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 12).frame(minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x2563EB)))
                    Button("Browse Templates") { coordinator.activeView = .gallery }
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 12).frame(minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.12)))
                }
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading).groupedCard()
        } else {
            HStack {
                Text(msg.text)
                    .font(.system(size: 15))
                    .lineSpacing(3)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                Spacer(minLength: 24)
            }
        }
    }

    private var quickSuggestionsSection: some View {
        let cols = horizontalSizeClass == .regular
            ? [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
            : [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
        return VStack(alignment: .leading, spacing: 8) {
            Text("Quick tweaks")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 2)
            LazyVGrid(columns: cols, spacing: 8) {
                chip("Larger text", "Use larger text for key numbers")
                chip("Add sparkline", "Add a trend sparkline chart")
                chip("Add quick-add", "Add a quick-add button row")
                chip("Add QR code", "Add a scannable QR code")
                chip("Connect Reminders", "Connect Apple Reminders tasks")
                if FeatureFlags.healthKit {
                    chip("Daily steps", "Show my daily steps from Apple Health")
                } else {
                    chip("Deep berry look", "Change palette to deep berry")
                }
            }
        }
        .padding(.top, 2)
    }

    private var pausedByokMcpDock: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Choose how to build widgets")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.primary)
                Text("Hosted Widget AI is paused. Connect a key or use an assistant.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if coordinator.remoteConfig.byokEnabled {
                Button {
                    coordinator.activeView = .settings
                    coordinator.settingsPath = [.aiProvider]
                } label: {
                    Text("Connect own API key")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0x2563EB)))
                }
                .buttonStyle(.plain)
            }

            if coordinator.remoteConfig.mcpEnabled {
                HStack(spacing: 8) {
                    mcpQuickButton("ChatGPT", urlString: coordinator.remoteConfig.chatgptPluginUrl)
                    mcpQuickButton("Claude", urlString: coordinator.remoteConfig.claudePluginUrl)
                    mcpQuickButton("Gemini", urlString: coordinator.remoteConfig.geminiPluginUrl)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 0.5)
        )
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .readableContentWidth(700)
        .background {
            LinearGradient(
                colors: [
                    Color(uiColor: .systemGroupedBackground).opacity(0),
                    Color(uiColor: .systemGroupedBackground).opacity(0.92),
                    Color(uiColor: .systemGroupedBackground),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
    }

    private func mcpQuickButton(_ title: String, urlString: String) -> some View {
        Button {
            if let url = URL(string: urlString) { openURL(url) }
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.secondary.opacity(colorScheme == .dark ? 0.18 : 0.12)))
        }
        .buttonStyle(.plain)
    }

    private var dock: some View {
        let placeholderText: String = {
            guard let d = draft else { return "Describe a widget to build…" }
            return "Ask AI to tweak \"\(d.title)\"…"
        }()
        let hasText = !coordinator.studioPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(alignment: .leading, spacing: 10) {
            TextField(
                placeholderText,
                text: Binding(get: { coordinator.studioPrompt }, set: { coordinator.studioPrompt = $0 }),
                axis: .vertical
            )
            .font(.system(size: 16))
            .lineLimit(2...5)
            .frame(minHeight: 42, alignment: .topLeading)
            .focused($focused)
            .disabled(coordinator.generating)
            .onSubmit {
                focused = false
                coordinator.submitStudioPrompt(coordinator.studioPrompt)
            }

            HStack(spacing: 8) {
                StudioModelMenu()
                    .disabled(coordinator.generating)
                StudioSourcesMenu()
                    .disabled(coordinator.generating)
                Spacer(minLength: 4)
                Button {
                    focused = false
                    coordinator.submitStudioPrompt(coordinator.studioPrompt)
                } label: {
                    Group {
                        if coordinator.generating {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(hasText ? Color.white : Color.secondary)
                        }
                    }
                    .frame(width: 36, height: 36)
                    .background(
                        Circle().fill(
                            coordinator.generating
                                ? Color(hex: 0x2563EB).opacity(0.75)
                                : (hasText ? Color(hex: 0x2563EB) : Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08))
                        )
                    )
                }
                .disabled(coordinator.generating || !hasText)
                .accessibilityLabel(coordinator.generating ? "Building widget" : "Send prompt")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10), lineWidth: 1)
        )
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .readableContentWidth(700)
        .background {
            LinearGradient(
                colors: [
                    Color(uiColor: .systemGroupedBackground).opacity(0),
                    Color(uiColor: .systemGroupedBackground).opacity(0.92),
                    Color(uiColor: .systemGroupedBackground),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
    }

    private func chip(_ title: String, _ prompt: String) -> some View {
        Button { coordinator.submitStudioPrompt(prompt) } label: {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 38, alignment: .center)
                .padding(.horizontal, 10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.secondary.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(coordinator.generating)
    }
}

#Preview("Studio Empty") {
    UnifiedStudioView()
        .environment(PreviewSupport.make())
}
#Preview("Studio — Meeting Loaded") {
    UnifiedStudioView()
        .environment(PreviewSupport.make { $0.openWidgetInStudio("w-meeting") })
}
#Preview("Studio — Dark") {
    UnifiedStudioView()
        .environment(PreviewSupport.make(appearance: .dark) { $0.openWidgetInStudio("w-pickleball") })
}
