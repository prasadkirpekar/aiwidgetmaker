import Foundation
import SharedKit

extension AppCoordinator {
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
                galleryTemplates = SeedTemplates.bundledV2Templates()
            }
            if galleryTemplates.isEmpty {
                templatesLoadError = FriendlyError.message(for: error)
            }
        }
    }

    public func useTemplate(_ tpl: SeedTemplates.GalleryTemplate, customize: Bool, preferredFamily: WidgetFamilySize? = nil) {
        let newId = "w-" + UUID().uuidString.prefix(8).lowercased()
        var spec = tpl.makeSpec(newId: newId)
        spec.family = preferredFamily ?? tpl.family
        var st = tpl.initialState.reconciled(with: spec)
        st.widgetId = newId
        let w = StudioWidget(spec: spec, state: st, detectedOnHomeScreen: false)
        widgets.insert(w, at: 0)
        persistWidget(w)
        if WidgetDataRefresher.hasMediaNodes(in: spec) {
            Task { await self.refreshWidgetLiveData(newId) }
        }
        if customize {
            draftWidgetId = newId
            let msg = "Loaded \"\(spec.title)\". Chat below to tweak it, or tap the paintbrush to customize style & content."
            widgetChats[newId] = [ChatMsg(role: "assistant", text: msg, widgetId: newId)]
            studioMessages = []
            activeView = .studio; path = []
        } else {
            activeView = .widgets; path = []
            toast = "Template added"
        }
        reloadWidgets()
    }
}
