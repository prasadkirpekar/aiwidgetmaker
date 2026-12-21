import SwiftUI
import SharedKit

/// Shared preview factory: a coordinator pre-seeded with the 4 canonical
/// widgets (in-memory; no SwiftData attach, no network, no prompts).
/// Appearance defaults to Light so light/dark canvas variants differ visibly.
enum PreviewSupport {
    static func make(appearance: AppearanceMode = .light,
                     seeded: Bool = true,
                     _ configure: (AppCoordinator) -> Void = { _ in }) -> AppCoordinator {
        let coordinator = AppCoordinator()
        coordinator.onboarded = true
        coordinator.appearance = appearance
        if seeded {
            coordinator.widgets = SeedTemplates.canonical.map {
                StudioWidget(spec: $0, snapshot: SeedTemplates.canonicalSnapshot(for: $0), detectedOnHomeScreen: true)
            }
        }
        configure(coordinator)
        return coordinator
    }
}

extension View {
    /// Standard preview environment for app screens/sheets.
    func previewScreen(_ coordinator: AppCoordinator) -> some View {
        environment(coordinator)
    }
}
