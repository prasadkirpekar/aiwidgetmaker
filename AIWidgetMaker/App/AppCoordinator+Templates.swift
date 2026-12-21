import Foundation
import SharedKit

extension AppCoordinator {
    // MARK: Templates

    public func refreshTemplates(force: Bool = false) async {
        guard !isRefreshingTemplates else { return }
        if !force && TemplateCatalogService.isCacheFresh() && !galleryTemplates.isEmpty {
            return
        }
        isRefreshingTemplates = true
        templatesLoadError = nil
        defer { isRefreshingTemplates = false }
        do {
            let remote = try await TemplateCatalogService.fetchRemote()
            if !remote.isEmpty {
                galleryTemplates = remote
                if galleryFilter != "all" && !remote.contains(where: { $0.category == galleryFilter }) {
                    galleryFilter = "all"
                }
            }
        } catch {
            if galleryTemplates.isEmpty {
                templatesLoadError = FriendlyError.message(for: error)
            }
        }
    }

    public func useTemplate(_ tpl: SeedTemplates.GalleryTemplate, customize: Bool, preferredFamily: WidgetFamilySize? = nil) {
        do {
            let newId = "w-" + UUID().uuidString.prefix(8).lowercased()
            var spec = try tpl.makeSpec(newId: newId)
            spec.preferredFamily = preferredFamily ?? tpl.showcaseFamily
            var snap = tpl.snapshot; snap.widgetId = newId
            let w = StudioWidget(spec: spec, snapshot: snap, detectedOnHomeScreen: false)
            widgets.insert(w, at: 0)
            persistWidget(w)
            if WidgetDataRefresher.hasMediaNodes(spec.rootNode) {
                Task { await self.refreshWidgetLiveData(newId) }
            }
            if customize {
                draftWidgetId = newId
                let customizePrompt = "Loaded \"\(spec.title)\". Chat below to tweak it, or tap the paintbrush to customize style & content."
                widgetChats[newId] = [ChatMsg(role: "assistant", text: customizePrompt, widgetId: newId)]
                studioMessages = []
                activeView = .studio; path = []
            } else {
                activeView = .widgets; path = []
                toast = "Template added"
            }
            reloadWidgets()
        } catch {
            toast = "Template could not be loaded"
        }
    }
}
