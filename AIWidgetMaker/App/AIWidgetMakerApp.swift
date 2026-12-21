import SwiftUI
import SwiftData
import Observation
import AppIntents
import SharedKit

struct AIWidgetMakerAppIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [SharedKitAppIntentsPackage.self] }
}

// LLD §2/§5 — @main entry: SwiftData container in the App Group store,
// StoreKit listener, deep-link router, lastAppOpenDate for the 7d pause.
@main
struct AIWidgetMakerApp: App {
    @State private var coordinator = AppCoordinator()
    @Environment(\.scenePhase) private var scenePhase

    private var modelContainer: ModelContainer = {
        let schema = Schema([WidgetRecord.self, ChatMessageRecord.self, CreditLedgerRecord.self, DataSourceRecord.self, RemoteMCPRecord.self])
        let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroupStore.groupID)
        do {
            if let groupURL {
                let config = ModelConfiguration(schema: schema, url: groupURL.appendingPathComponent("aiwidgetmaker.sqlite"))
                return try ModelContainer(for: schema, configurations: [config])
            }
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            return try ModelContainer(for: schema, configurations: [fallback])
        } catch {
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            return try! ModelContainer(for: schema, configurations: [fallback])
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(coordinator)
                .onAppear {
                    coordinator.attach(modelContext: modelContainer.mainContext)
                    coordinator.touchAppOpen()
                }
                .onOpenURL { url in coordinator.handleDeepLink(url) }
                .task {
                    AppGroupStore.touchLastAppOpen()
                    let isScreenshot = ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("AIWM_SCREEN=") })
                    if !isScreenshot {
                        await coordinator.syncWidgetAICredits()
                    }
                    await coordinator.storeKit.loadProducts()
                }
        }
        .modelContainer(modelContainer)
    }

    // scenePhase handling lives in RootView (needs @Environment there).
}

struct RootView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if !coordinator.onboarded {
                OnboardingFlowView()
            } else {
                MainShellView()
            }
        }
        .preferredColorScheme(coordinator.appearance == .system ? nil : (coordinator.appearance == .dark ? .dark : .light))
        .dismissKeyboardOnTapOutside()
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                coordinator.touchAppOpen()
                coordinator.detectHomeScreenWidgets()
            }
        }
        .toastOverlay(text: coordinator.toast) { coordinator.toast = nil }
    }
}

extension View {
    func toastOverlay(text: String?, dismiss: @escaping () -> Void) -> some View {
        overlay(alignment: .bottom) {
            if let text, !text.isEmpty {
                Text(text)
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Capsule().fill(Color(hex: 0x0F172A)))
                    .foregroundStyle(Color(hex: 0xF8FAFC))
                    .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                    .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: text) {
                        try? await Task.sleep(nanoseconds: 2_400_000_000)
                        dismiss()
                    }
                    .onTapGesture { dismiss() }
            }
        }
        .animation(.easeOut(duration: 0.18), value: text)
    }
}
