import Foundation
import UIKit
import SharedKit

extension AppCoordinator {
    private static let importedWidgetMapKey = "mcp.importedWidgetMap"

    @MainActor
    @discardableResult
    public func importSharedWidget(
        id: String,
        fetcher: (String) async throws -> MCPImportPayload = { try await MCPImportService.fetch(id: $0) }
    ) async -> StudioWidget? {
        guard MCPImportService.isValidID(id) else {
            toast = MCPImportError.invalidID.errorDescription
            return nil
        }

        let payload: MCPImportPayload
        do {
            payload = try await fetcher(id)
        } catch {
            toast = (error as? LocalizedError)?.errorDescription ?? "Couldn't open that widget link."
            return nil
        }

        var map = (Self.defaults.dictionary(forKey: Self.importedWidgetMapKey) as? [String: String]) ?? [:]
        let existingLocalId = map[id]
        let existingIndex = existingLocalId.flatMap { localId in widgets.firstIndex(where: { $0.id == localId }) }

        var spec: WidgetSpec
        var st: WidgetState

        if let incomingSpec = payload.spec {
            spec = incomingSpec
            st = payload.initialState ?? WidgetRuntime.initialState(for: spec, widgetId: spec.id)
        } else if let legacy = payload.legacyPayload {
            if isSignedInWithApple,
               let converted = try? await WidgetGenerationClient().convertLegacyV1(
                rawSpecJSON: legacy.rawSpecJSON,
                rawSnapshotJSON: legacy.rawSnapshotJSON
               ) {
                spec = converted.spec
                st = converted.state
            } else {
                let placeholder = StudioWidget.legacyPlaceholder(payload: legacy)
                widgets.insert(placeholder, at: 0)
                openWidgetInStudio(placeholder.id)
                toast = "Imported older widget — tap Upgrade to convert"
                return placeholder
            }
        } else {
            toast = MCPImportError.invalidPayload.errorDescription
            return nil
        }

        let localId: String
        let wasUpdate: Bool
        if let idx = existingIndex {
            localId = widgets[idx].id
            spec.id = localId
            if payload.initialState == nil && payload.spec != nil {
                st = widgets[idx].state
            }
            wasUpdate = true
        } else {
            localId = "w-mcp-" + UUID().uuidString.prefix(8).lowercased()
            spec.id = localId
            wasUpdate = false
        }
        st.widgetId = localId
        st = st.reconciled(with: spec)

        let detected = existingIndex.map { widgets[$0].detectedOnHomeScreen } ?? false
        let widget = StudioWidget(spec: spec, state: st, detectedOnHomeScreen: detected)

        if let idx = existingIndex {
            widgets[idx] = widget
        } else {
            widgets.insert(widget, at: 0)
        }

        map[id] = localId
        Self.defaults.set(map, forKey: Self.importedWidgetMapKey)
        persistWidget(widget, reload: true)

        if spec.hasLiveSources || WidgetDataRefresher.hasMediaNodes(in: spec) {
            Task { await self.refreshWidgetLiveData(localId) }
        }

        openWidgetInStudio(localId)
        if widgetChats[localId]?.isEmpty ?? true {
            let msg = wasUpdate
                ? "Updated \"\(spec.title)\" from your link. Ask below to tweak it, or tap the paintbrush to customize."
                : "Imported \"\(spec.title)\". Ask below to tweak it, or tap the paintbrush to customize."
            widgetChats[localId] = [ChatMsg(role: "assistant", text: msg, widgetId: localId)]
            persistChats(widgetId: localId)
        }
        toast = wasUpdate ? "Updated \"\(spec.title)\"" : "Imported \"\(spec.title)\""
        return widget
    }

    public func importWidgetFromUserInput(_ raw: String) {
        guard let importId = Self.parseImportID(fromUserInput: raw) else {
            toast = MCPImportError.invalidID.errorDescription
            return
        }
        Task { @MainActor in
            await self.importSharedWidget(id: importId)
        }
    }

    public func buildExternalAIEditPrompt(title: String, id: String, editToken: String) -> String {
        """
        Edit my AI Widget Maker widget "\(title)" (id: \(id), edit_token: \(editToken)).
        Load it with get_widget, apply my changes, then save it with update_widget.

        Changes I want:
        -
        """
    }

    public func buildExternalAIEditPrompt(_ id: String) -> String? {
        guard let json = exportWidgetJSON(id),
              let w = widgets.first(where: { $0.id == id }) else {
            return nil
        }
        return """
        Update my AI Widget Maker widget "\(w.title)" using the AI Widget Maker connector (call get_widget_schema if needed, apply my changes, then call create_widget and give me the clickable import link).

        Current widget:
        \(json)

        Changes I want:
        -
        """
    }

    public func copyWidgetForExternalAI(_ id: String) {
        guard let w = widgets.first(where: { $0.id == id }), !w.isLegacyFormat1 else {
            toast = "Couldn't copy this widget"
            return
        }
        toast = "Preparing edit link…"
        Task { @MainActor in
            await self.prepareExternalAIEditCopy(widgetId: w.id)
        }
    }

    @MainActor
    @discardableResult
    public func prepareExternalAIEditCopy(
        widgetId: String,
        creator: (String, WidgetSpec, WidgetState) async throws -> MCPCreatedImport = {
            try await MCPImportService.create(title: $0, spec: $1, initialState: $2)
        }
    ) async -> String? {
        guard let w = widgets.first(where: { $0.id == widgetId }), !w.isLegacyFormat1 else {
            toast = "Couldn't copy this widget"
            return nil
        }
        do {
            let created = try await creator(w.title, w.spec, w.state)
            var map = (Self.defaults.dictionary(forKey: Self.importedWidgetMapKey) as? [String: String]) ?? [:]
            map[created.id] = w.id
            Self.defaults.set(map, forKey: Self.importedWidgetMapKey)

            let prompt = buildExternalAIEditPrompt(title: w.title, id: created.id, editToken: created.editToken)
            UIPasteboard.general.string = prompt
            toast = "Copied — paste into ChatGPT or Claude"
            return prompt
        } catch {
            if let fallback = buildExternalAIEditPrompt(widgetId) {
                UIPasteboard.general.string = fallback
                toast = "Copied offline prompt — paste into ChatGPT or Claude"
                return fallback
            }
            toast = "Couldn't copy this widget"
            return nil
        }
    }
}
