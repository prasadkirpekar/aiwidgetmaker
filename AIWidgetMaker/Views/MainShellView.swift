import SwiftUI
import UIKit
import SharedKit

// Root shell: Borderless Claude-style 4-tab bottom bar (Studio | My Widgets | Templates | Settings).
// Keeps all 4 NavigationStacks mounted so scroll & navigation state persist across tab switches,
// and hides the bar cleanly while the keyboard is up or when pushed into a detail route.
struct MainShellView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var isKeyboardVisible = false

    private var showBottomBar: Bool {
        !isKeyboardVisible && coordinator.path.isEmpty
    }

    var body: some View {
        @Bindable var c = coordinator
        VStack(spacing: 0) {
            ZStack {
                NavigationStack(path: $c.studioPath) {
                    UnifiedStudioView()
                        .navigationDestination(for: Route.self, destination: routeDestination)
                }
                .opacity(c.activeView == .studio ? 1 : 0)
                .allowsHitTesting(c.activeView == .studio)
                .accessibilityHidden(c.activeView != .studio)

                NavigationStack(path: $c.widgetsPath) {
                    MyWidgetsBoardView()
                        .navigationDestination(for: Route.self, destination: routeDestination)
                }
                .opacity(c.activeView == .widgets ? 1 : 0)
                .allowsHitTesting(c.activeView == .widgets)
                .accessibilityHidden(c.activeView != .widgets)

                NavigationStack(path: $c.galleryPath) {
                    TemplateGalleryView()
                        .navigationDestination(for: Route.self, destination: routeDestination)
                }
                .opacity(c.activeView == .gallery ? 1 : 0)
                .allowsHitTesting(c.activeView == .gallery)
                .accessibilityHidden(c.activeView != .gallery)

                NavigationStack(path: $c.settingsPath) {
                    SettingsRootView()
                        .navigationDestination(for: Route.self, destination: routeDestination)
                }
                .opacity(c.activeView == .settings ? 1 : 0)
                .allowsHitTesting(c.activeView == .settings)
                .accessibilityHidden(c.activeView != .settings)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showBottomBar {
                borderlessBottomBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .tint(Color(hex: 0x2563EB))
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeInOut(duration: 0.18)) {
                isKeyboardVisible = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeInOut(duration: 0.18)) {
                isKeyboardVisible = false
            }
        }
        .sheet(isPresented: Binding(
            get: { coordinator.activeSheet != nil },
            set: { if !$0 { coordinator.activeSheet = nil } }
        )) {
            SheetHostView()
        }
    }

    private var borderlessBottomBar: some View {
        let activeFill = Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.08)
        let bg = Color(uiColor: .systemGroupedBackground)

        return HStack(spacing: 0) {
            tabButton(tab: .studio, title: "Studio", icon: "sparkles", activeIcon: "sparkles", activeFill: activeFill)
            tabButton(tab: .widgets, title: "My Widgets", icon: "square.grid.2x2", activeIcon: "square.grid.2x2.fill", activeFill: activeFill)
            tabButton(tab: .gallery, title: "Templates", icon: "rectangle.on.rectangle", activeIcon: "rectangle.on.rectangle.fill", activeFill: activeFill)
            tabButton(tab: .settings, title: "Settings", icon: "gearshape", activeIcon: "gearshape.fill", activeFill: activeFill)
        }
        .frame(maxWidth: horizontalSizeClass == .regular ? 560 : .infinity)
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
        .background(bg.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [bg.opacity(0), bg],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 12)
            .offset(y: -12)
            .allowsHitTesting(false)
        }
    }

    private func tabButton(
        tab: AppTab,
        title: String,
        icon: String,
        activeIcon: String,
        activeFill: Color
    ) -> some View {
        let isActive = coordinator.activeView == tab
        return Button {
            guard coordinator.activeView != tab else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.easeInOut(duration: 0.18)) {
                coordinator.activeView = tab
            }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: isActive ? activeIcon : icon)
                    .font(.system(size: 18, weight: isActive ? .semibold : .medium))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isActive ? Color.primary : Color.secondary)
            .padding(.horizontal, 10)
            .frame(minWidth: 68, minHeight: 44)
            .background(
                Capsule()
                    .fill(isActive ? activeFill : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }

    @ViewBuilder
    private func routeDestination(_ route: Route) -> some View {
        switch route {
        case .inspector(let id): WidgetSettingsContent(widgetId: id, asPage: true)
        case .dataSources: DataSourcesView()
        case .aiProvider: AIProviderSettingsView()
        case .byokProvider(let pid): BYOKProviderDetailView(providerId: pid)
        case .ledger: UsageLedgerView()
        }
    }
}

struct SheetHostView: View {
    @Environment(AppCoordinator.self) private var coordinator

    var body: some View {
        Group {
            switch coordinator.activeSheet {
            case .paywall: BuyCreditsPaywallSheet()
            case .addToHome(let id): AddToHomeScreenSheet(widgetId: id)
            case .consent: AIConsentSheet()
            case .widgetAccess(let source): AllowWidgetAccessSheet(sourceName: source)
            case .addSource(let kind): AddDataSourceSheet(initialKind: kind)
            case .widgetSettings(let id): WidgetSettingsSheet(widgetId: id)
            case .widgetCustomizer(let id): WidgetCustomizerSheet(widgetId: id)
            case .appleSignIn(let resumePaywall): AppleSignInSheet(resumePaywall: resumePaywall)
            case nil: EmptyView()
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Canvas Previews
#Preview("Studio — Light") {
    MainShellView()
        .environment(PreviewSupport.make())
}
#Preview("Studio — Dark") {
    MainShellView()
        .environment(PreviewSupport.make(appearance: .dark))
}
#Preview("My Widgets") {
    MainShellView()
        .environment(PreviewSupport.make { $0.activeView = .widgets })
}
#Preview("Templates") {
    MainShellView()
        .environment(PreviewSupport.make { $0.activeView = .gallery })
}
#Preview("Settings") {
    MainShellView()
        .environment(PreviewSupport.make { $0.activeView = .settings })
}
