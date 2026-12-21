import Foundation
import os
import UIKit
import SwiftData
import SharedKit

extension AppCoordinator {
    // MARK: Widget actions (app-side interactive buttons, 0 credits)

    public func applyAction(widgetId: String, action: WidgetAction) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard let idx = widgets.firstIndex(where: { $0.id == widgetId }) else { return }
        var w = widgets[idx]
        switch action {
        case .incrementCounter(let key, let step, let minValue, let maxValue, let wrap):
            SnapshotMutator.increment(&w.snapshot, counterKey: key, step: step, minValue: minValue, maxValue: maxValue, wrapToZero: wrap)
        case .undoCounter:
            SnapshotMutator.undo(&w.snapshot)
        case .toggleChecklistItem(let itemsKey, let index):
            SnapshotMutator.toggleChecklist(&w.snapshot, itemsKey: itemsKey, index: index)
        case .toggleFlag(let flagKey):
            SnapshotMutator.toggleFlag(&w.snapshot, flagKey: flagKey)
        case .cycleState(let stateKey, let options):
            SnapshotMutator.cycleState(&w.snapshot, stateKey: stateKey, options: options)
        case .setState(let stateKey, let value):
            SnapshotMutator.setState(&w.snapshot, stateKey: stateKey, value: value)
        case .refreshData:
            Task { await self.refreshWidgetLiveData(widgetId) }
            return
        case .openURL(let template, _):
            if let url = URL(string: template) { UIApplication.shared.open(url) }
        case .openAskAI(let wid):
            openWidgetInStudio(wid)
            return
        case .confirmableWrite(let actionId, let tool, _):
            let outcome = ConfirmWriteGate.evaluate(widgetId: widgetId, actionId: actionId)
            if outcome == .awaitingSecondTap {
                w.snapshot.lastError = "Tap again to confirm"
                widgets[idx] = w; persistWidget(w, reload: true); return
            }
            w.snapshot.lastError = nil
            w.snapshot.strings["footerMeta"] = "Running · \(tool)..."
            widgets[idx] = w
            persistWidget(w, reload: true)
            Task {
                let resultStatus = await ConfirmWriteGate.executeConfirmedMCPWrite(widgetId: widgetId, mcpToolName: tool)
                await MainActor.run {
                    self.updateAndPersistWidget(id: widgetId) { updated in
                        updated.snapshot.strings["footerMeta"] = resultStatus
                        updated.snapshot.updatedAt = Date()
                    }
                }
            }
            return
        }
        widgets[idx] = w
        persistWidget(w, reload: true)
    }

    func mergeMissingSnapshotKeys(from patch: WidgetSnapshot, into target: inout WidgetSnapshot) {
        for (k, v) in patch.strings where target.strings[k] == nil { target.strings[k] = v }
        for (k, v) in patch.numbers where target.numbers[k] == nil { target.numbers[k] = v }
        for (k, v) in patch.stringArrays where target.stringArrays[k] == nil { target.stringArrays[k] = v }
        for (k, v) in patch.numberArrays where target.numberArrays[k] == nil { target.numberArrays[k] = v }
        for (k, v) in patch.timestamps where target.timestamps[k] == nil { target.timestamps[k] = v }
        for (k, v) in patch.checklists where target.checklists[k] == nil { target.checklists[k] = v }
    }

    func applySnapshotPatch(from patch: WidgetSnapshot, into target: inout WidgetSnapshot) {
        for (k, v) in patch.strings { target.strings[k] = v }
        for (k, v) in patch.numbers { target.numbers[k] = v }
        for (k, v) in patch.stringArrays { target.stringArrays[k] = v }
        for (k, v) in patch.numberArrays { target.numberArrays[k] = v }
        for (k, v) in patch.timestamps { target.timestamps[k] = v }
        for (k, v) in patch.checklists { target.checklists[k] = v }
    }

    public func updateSpec(_ spec: WidgetSpec, widgetId: String) {
        updateAndPersistWidget(id: widgetId) { $0.spec = spec }
    }

    public func updateSnapshot(_ snapshot: WidgetSnapshot, widgetId: String) {
        updateAndPersistWidget(id: widgetId) {
            $0.snapshot = snapshot
            $0.snapshot.widgetId = widgetId
            $0.snapshot.updatedAt = Date()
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
              let previous = history.popLast(),
              let idx = widgets.firstIndex(where: { $0.id == widgetId }) else { return }
        specHistory[widgetId] = history
        updateAndPersistWidget(id: widgetId) { $0.spec = previous }
        appendStudioMessage(ChatMsg(role: "assistant", text: "Reverted \"\(previous.title)\" to its previous version.", widgetId: widgetId))
        toast = "Reverted last edit"
    }

    public func duplicateWidget(_ id: String) {
        guard let original = widgets.first(where: { $0.id == id }) else { return }
        let newId = "w-copy-" + UUID().uuidString.prefix(8).lowercased()
        var copySpec = original.spec
        copySpec.id = newId
        let baseTitle = String(original.spec.title.prefix(27)).trimmingCharacters(in: .whitespaces)
        copySpec.title = "\(baseTitle) Copy"
        var copySnap = original.snapshot
        copySnap.widgetId = newId
        let copy = StudioWidget(spec: copySpec, snapshot: copySnap, detectedOnHomeScreen: false)
        widgets.insert(copy, at: 0)
        persistWidget(copy, reload: true)
        toast = "Widget duplicated"
    }

    public func exportWidgetJSON(_ id: String) -> String? {
        guard let w = widgets.first(where: { $0.id == id }) else { return nil }
        guard let data = try? JSONCoders.prettyISOEncoder.encode(WidgetBuildResult(spec: w.spec, initialSnapshot: w.snapshot)) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    public func importWidgetJSON(_ raw: String) throws -> StudioWidget {
        let parsed: WidgetBuildResult
        do {
            parsed = try WidgetJSONParser.parseBuildResult(raw)
        } catch {
            os_log("importWidgetJSON parse failed: %{public}@", log: .default, type: .error, String(describing: error))
            throw error
        }
        var spec = parsed.spec
        spec.id = "w-imp-" + UUID().uuidString.prefix(8).lowercased()
        var snap = parsed.initialSnapshot ?? WidgetSnapshot(widgetId: spec.id)
        snap.widgetId = spec.id
        SnapshotMutator.refreshDerivedLabels(&snap)
        let imported = StudioWidget(spec: spec, snapshot: snap, detectedOnHomeScreen: false)
        widgets.insert(imported, at: 0)
        persistWidget(imported, reload: true)
        if spec.dataSourceBindings.contains(where: { $0.sourceType != .local }) || WidgetDataRefresher.hasMediaNodes(spec.rootNode) {
            Task { await self.refreshWidgetLiveData(imported.id) }
        }
        toast = "Imported \"\(spec.title)\""
        return imported
    }
}
