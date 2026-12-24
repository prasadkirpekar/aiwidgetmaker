import SwiftUI
import SharedKit

enum PreviewSupport {
    static func make(
        appearance: AppearanceMode = .light,
        seeded: Bool = true,
        _ configure: (AppCoordinator) -> Void = { _ in }
    ) -> AppCoordinator {
        let coordinator = AppCoordinator()
        coordinator.onboarded = true
        coordinator.appearance = appearance
        if seeded {
            coordinator.widgets = SeedTemplates.canonical.map {
                StudioWidget(spec: $0, state: SeedTemplates.canonicalState(for: $0), detectedOnHomeScreen: true)
            }
        }
        configure(coordinator)
        return coordinator
    }
}

extension View {
    func previewScreen(_ coordinator: AppCoordinator) -> some View {
        environment(coordinator)
    }
}
