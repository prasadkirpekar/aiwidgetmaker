import Foundation
import os
import UIKit
import SwiftData
import SharedKit

extension AppCoordinator {
    public func applyAction(widgetId: String, action: WidgetAction) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard let idx = widgets.firstIndex(where: { $0.id == widgetId }),
              !widgets[idx].isLegacyFormat1 else { return }
        var w = widgets[idx]
        switch action {
        case .increment, .toggleItem, .toggleFlag, .cycle, .set, .reset, .pushSeries, .batch, .undo:
            w.state = WidgetRuntime.applyAction(spec: w.spec, state: w.state, action: action)
            widgets[idx] = w
            persistWidget(w, reload: true)
        case .refresh:
            Task { await self.refreshWidgetLiveData(widgetId) }
        case .openURL(let template):
            let derived = WidgetRuntime.evaluateDerived(spec: w.spec, values: w.state.values)
            let resolved = WidgetRuntime.interpolate(template, values: w.state.values, derived: derived, stateTypes: w.spec.stateTypesMap)
            if let url = URL(string: resolved), url.scheme?.lowercased() == "https" {
                UIApplication.shared.open(url)
            }
        case .askAI:
            openWidgetInStudio(widgetId)
        case .confirmWrite(let source, let write, let args):
            let actionId = "\(source):\(write)"
            let outcome = ConfirmWriteGate.evaluate(widgetId: widgetId, actionId: actionId)
            if outcome == .awaitingSecondTap {
                w.state.lastError = "Tap again to confirm"
                widgets[idx] = w
                persistWidget(w, reload: true)
                return
            }
            w.state.lastError = "Running · \(write)…"
            widgets[idx] = w
            persistWidget(w, reload: true)
            let dict = Dictionary(uniqueKeysWithValues: (args ?? []).map { arg -> (String, Any) in
                switch arg.value {
                case .string(let s): return (arg.name, s)
                case .number(let n): return (arg.name, n)
                case .bool(let b): return (arg.name, b)
                }
            })
            let json = (try? JSONSerialization.data(withJSONObject: dict)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
            Task {
                let status = await ConfirmWriteGate.executeConfirmedMCPWrite(
                    widgetId: widgetId,
                    sourceId: source,
                    writeTool: write,
                    argumentsJSON: json
                )
                await MainActor.run {
                    self.updateAndPersistWidget(id: widgetId) { updated in
                        updated.state.lastError = status
                        updated.state.updatedAt = Date()
                    }
                }
            }
        }
    }

    public func updateSpec(_ spec: WidgetSpec, widgetId: String) {
        updateAndPersistWidget(id: widgetId) { $0.spec = spec }
    }

    public func updateState(_ state: WidgetState, widgetId: String) {
        updateAndPersistWidget(id: widgetId) {
            $0.state = state
            $0.state.widgetId = widgetId
            $0.state.updatedAt = Date()
        }
    }

    public func deleteWidget(_ id: String) {
        widgets.removeAll { $0.id == id }
        widgetChats.removeValue(forKey: id)
        specHistory.removeValue(forKey: id)
        store.deleteWidgetFiles(widgetId: id)
        syncIndex()
        if let ctx = modelContext,
           let rec = try? ctx.fetch(FetchDescriptor<WidgetRecord>(predicate: #Predicate { $0.id == id })).first {
            ctx.delete(rec); try? ctx.save()
        }
        if draftWidgetId == id { draftWidgetId = nil; studioMessages = [] }
        activeSheet = nil
        reloadWidgets()
        toast = "Widget deleted"
    }

    public func canUndoSpecEdit(_ widgetId: String) -> Bool {
        !(specHistory[widgetId] ?? []).isEmpty
    }

    public func undoLastSpecEdit(_ widgetId: String) {
        guard var history = specHistory[widgetId],
              let previous = history.popLast() else { return }
        specHistory[widgetId] = history
        updateAndPersistWidget(id: widgetId) { $0.spec = previous }
        appendStudioMessage(ChatMsg(role: "assistant", text: "Reverted \"\(previous.title)\" to its previous version.", widgetId: widgetId))
        toast = "Reverted last edit"
    }

    public func duplicateWidget(_ id: String) {
        guard let original = widgets.first(where: { $0.id == id }), !original.isLegacyFormat1 else { return }
        let newId = "w-copy-" + UUID().uuidString.prefix(8).lowercased()
        var copySpec = original.spec
        copySpec.id = newId
        let baseTitle = String(original.spec.title.prefix(27)).trimmingCharacters(in: .whitespaces)
        copySpec.title = "\(baseTitle) Copy"
        var copyState = original.state
        copyState.widgetId = newId
        let copy = StudioWidget(spec: copySpec, state: copyState, detectedOnHomeScreen: false)
        widgets.insert(copy, at: 0)
        persistWidget(copy, reload: true)
        toast = "Widget duplicated"
    }

    public func exportWidgetJSON(_ id: String) -> String? {
        guard let w = widgets.first(where: { $0.id == id }), !w.isLegacyFormat1 else { return nil }
        guard let data = try? JSONCoders.prettyISOEncoder.encode(w.spec) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @MainActor
    public func importWidgetJSON(_ raw: String) async throws -> StudioWidget {
        guard let data = raw.data(using: .utf8) else {
            throw AIServiceError.generationFailed("Invalid JSON text.")
        }
        let spec: WidgetSpec
        let state: WidgetState
        if isSignedInWithApple {
            let compiled = try await WidgetGenerationClient().compile(rawSpec: data)
            spec = compiled.spec
            state = compiled.state
        } else {
            spec = try JSONCoders.isoDecoder.decode(WidgetSpec.self, from: data)
            state = WidgetRuntime.initialState(for: spec, widgetId: spec.id)
        }
        var finalSpec = spec
        finalSpec.id = "w-imp-" + UUID().uuidString.prefix(8).lowercased()
        var finalState = state.reconciled(with: finalSpec)
        finalState.widgetId = finalSpec.id
        let imported = StudioWidget(spec: finalSpec, state: finalState, detectedOnHomeScreen: false)
        widgets.insert(imported, at: 0)
        persistWidget(imported, reload: true)
        if finalSpec.hasLiveSources || WidgetDataRefresher.hasMediaNodes(in: finalSpec) {
            await refreshWidgetLiveData(imported.id)
        }
        toast = "Imported \"\(finalSpec.title)\""
        return imported
    }
}
