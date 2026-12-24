import Foundation
import SwiftData
import WidgetKit
import SharedKit

extension AppCoordinator {
    public func attach(modelContext: ModelContext) {
        self.modelContext = modelContext
        loadPersistedData()
        storeKit.onServerBalanceSynced = { [weak self] bal in
            self?.credits = bal
        }
        storeKit.onCreditsGranted = { [weak self] amount, title, serverSynced in
            guard let self else { return }
            if !serverSynced { self.credits += amount }
            self.addLedger(type: "purchase", title: "+\(amount) Credits", meta: title, delta: amount)
            self.reloadWidgets()
        }
        storeKit.startListening()
        Task { await storeKit.loadProducts() }
        Task { await refreshAIConfig() }
        detectHomeScreenWidgets()
        if onboarded, let pendingId = pendingImportId {
            pendingImportId = nil
            Task { @MainActor in
                await self.importSharedWidget(id: pendingId)
            }
        }
        #if DEBUG
        applyScreenshotRouteIfNeeded()
        #endif
    }

    func loadPersistedData() {
        guard let ctx = modelContext else { return }
        do {
            let records = try ctx.fetch(FetchDescriptor<WidgetRecord>())
            var loaded: [StudioWidget] = []
            for r in records.sorted(by: { $0.createdAt > $1.createdAt }) {
                if let spec = try? JSONCoders.isoDecoder.decode(WidgetSpec.self, from: r.specJSON) {
                    if store.loadSpec(widgetId: r.id) == nil { store.saveSpec(spec) }
                    let st = store.loadState(widgetId: r.id)?.reconciled(with: spec)
                        ?? WidgetRuntime.initialState(for: spec, widgetId: spec.id)
                    if store.loadState(widgetId: r.id) == nil { store.saveState(st) }
                    loaded.append(StudioWidget(spec: spec, state: st, detectedOnHomeScreen: false))
                } else {
                    let legacySnap = try? Data(contentsOf: store.legacySnapshotURL(widgetId: r.id))
                    if let legacy = LegacyV1WidgetPayload.detect(
                        idFallback: r.id,
                        titleFallback: r.title,
                        specData: r.specJSON,
                        snapshotData: legacySnap
                    ) {
                        loaded.append(StudioWidget.legacyPlaceholder(payload: legacy))
                    }
                }
            }
            widgets = loaded
            if starterGrantedPendingLedger {
                let entry = CreditLedgerRecord(eventType: "grant", title: "+\(CreditCost.starterGrant) Free Starter Credits", subtitle: "Install · Welcome Bonus", deltaCredits: CreditCost.starterGrant)
                ctx.insert(entry); try? ctx.save()
                starterGrantedPendingLedger = false
            }
            let entries = try ctx.fetch(FetchDescriptor<CreditLedgerRecord>(sortBy: [SortDescriptor(\CreditLedgerRecord.createdAt, order: .reverse)]))
            ledger = entries.map { LedgerEntry(id: $0.id, type: $0.eventType, title: $0.title, meta: $0.subtitle, delta: $0.deltaCredits, date: $0.createdAt) }
            if ledger.isEmpty && credits >= CreditCost.starterGrant {
                ledger = [LedgerEntry(id: "l-grant", type: "grant", title: "+\(CreditCost.starterGrant) Free Starter Credits", meta: "Install · Welcome Bonus", delta: CreditCost.starterGrant, date: Date())]
            }
            let cachedById = Dictionary(uniqueKeysWithValues: store.loadSources().map { ($0.id, $0) })
            let dataSources = try ctx.fetch(FetchDescriptor<DataSourceRecord>())
            let mcpSources = try ctx.fetch(FetchDescriptor<RemoteMCPRecord>())
            var loadedEndpoints: [RemoteEndpoint] = dataSources.map { r in
                let hasToken = KeychainStore.read(key: r.keychainKeyRef ?? "source.secret.\(r.id)")?.isEmpty == false
                let cached = cachedById[r.id]
                return RemoteEndpoint(
                    id: r.id,
                    name: r.label,
                    url: r.endpointURL ?? "",
                    authHeader: r.authHeader ?? "",
                    tokenMask: hasToken ? "Saved securely on this iPhone" : "No token",
                    readOnly: r.readOnly,
                    enabled: r.isEnabled,
                    tools: [],
                    testStatus: r.lastTestSummary,
                    kind: RemoteSourceKind(rawValue: r.kind) ?? .restAPI,
                    httpMethod: cached?.httpMethod ?? "GET",
                    queryParams: cached?.queryParams ?? [],
                    requestBody: cached?.requestBody,
                    toolDescriptors: [],
                    sampleResponse: cached?.sampleResponse,
                    sampleSchema: cached?.sampleSchema ?? [],
                    sampleCapturedAt: cached?.sampleCapturedAt,
                    fields: cached?.fields ?? [],
                    writes: cached?.writes ?? []
                )
            }
            loadedEndpoints.append(contentsOf: mcpSources.map { r in
                let hasToken = KeychainStore.read(key: r.keychainKeyRef)?.isEmpty == false
                let tools = (try? JSONDecoder().decode([String].self, from: r.discoveredToolsJSON)) ?? []
                let cached = cachedById[r.id]
                return RemoteEndpoint(
                    id: r.id,
                    name: r.label,
                    url: r.serverURL,
                    authHeader: r.authHeader,
                    tokenMask: hasToken ? "Saved securely on this iPhone" : "No token",
                    readOnly: r.readOnly,
                    enabled: r.isEnabled,
                    tools: cached?.tools.map(\.name) ?? tools,
                    testStatus: r.lastTestSummary,
                    kind: .remoteMCP,
                    toolDescriptors: cached?.tools ?? tools.map { MCPToolDescriptor(name: $0) },
                    sampleResponse: cached?.sampleResponse,
                    sampleSchema: cached?.sampleSchema ?? [],
                    sampleCapturedAt: cached?.sampleCapturedAt,
                    fields: cached?.fields ?? [],
                    writes: cached?.writes ?? []
                )
            })
            // Merge any Apple Shortcut sources pushed via PushWidgetSourceDataIntent
            for sc in store.loadSources() where sc.kind == .shortcut {
                loadedEndpoints.append(RemoteEndpoint(
                    id: sc.id,
                    name: sc.name,
                    url: "",
                    authHeader: "",
                    tokenMask: "On-device Shortcut",
                    readOnly: true,
                    enabled: sc.enabled,
                    tools: [],
                    testStatus: "Updated via Shortcuts",
                    kind: .shortcut,
                    toolDescriptors: [],
                    sampleResponse: sc.sampleResponse,
                    sampleSchema: sc.sampleSchema,
                    sampleCapturedAt: sc.sampleCapturedAt,
                    fields: sc.fields,
                    writes: []
                ))
            }
            remoteEndpoints = loadedEndpoints
            syncSourcesIndex()
            syncIndex()
            reloadWidgets()
        } catch {
            // Leave persisted state empty if store cannot be read.
        }
    }

    public func persistWidget(_ widget: StudioWidget, reload: Bool = false) {
        guard !widget.isLegacyFormat1 else { return }
        store.saveSpec(widget.spec)
        let savedState = store.saveState(widget.state)
        if let idx = widgets.firstIndex(where: { $0.id == widget.id }) {
            widgets[idx].state = savedState
        }
        syncIndex()
        if let ctx = modelContext {
            let id = widget.id
            let encoded = (try? JSONCoders.isoEncoder.encode(widget.spec)) ?? Data()
            if let record = try? ctx.fetch(FetchDescriptor<WidgetRecord>(predicate: #Predicate { $0.id == id })).first {
                record.title = widget.spec.title
                record.specJSON = encoded
                record.showInWidgetPicker = true
                record.updatedAt = Date(); record.lastOpenedAt = Date()
            } else {
                ctx.insert(WidgetRecord(id: id, title: widget.spec.title, specJSON: encoded, showInWidgetPicker: true))
            }
            try? ctx.save()
        }
        if reload { reloadWidgets() }
    }

    func updateAndPersistWidget(id: String, reload: Bool = true, mutate: (inout StudioWidget) -> Void) {
        guard let idx = widgets.firstIndex(where: { $0.id == id }) else { return }
        var w = widgets[idx]
        mutate(&w)
        widgets[idx] = w
        persistWidget(w, reload: reload)
    }

    public func syncIndex() {
        store.saveIndex(widgets.map {
            WidgetIndexEntry(id: $0.id, title: $0.title, subtitle: $0.sourcesLabel, showInWidgetPicker: true)
        })
    }

    public func syncSourcesIndex() {
        store.saveSources(remoteEndpoints.map { $0.toSharedConfig() })
    }

    public func reloadWidgets() {
        WidgetCenter.shared.reloadAllTimelines()
        WidgetCenter.shared.invalidateConfigurationRecommendations()
    }

    public func touchAppOpen() {
        AppGroupStore.touchLastAppOpen()
        syncShortcutSourcesFromAppGroup()
        syncStatesFromAppGroup()
        detectHomeScreenWidgets()
        Task { await refreshAllBoundWidgets() }
    }

    public func syncShortcutSourcesFromAppGroup() {
        let onDisk = store.loadSources().filter { $0.kind == .shortcut }
        guard !onDisk.isEmpty else { return }
        for sc in onDisk {
            let ep = RemoteEndpoint(
                id: sc.id,
                name: sc.name,
                url: "",
                authHeader: "",
                tokenMask: "On-device Shortcut",
                readOnly: true,
                enabled: sc.enabled,
                tools: [],
                testStatus: "Updated via Shortcuts",
                kind: .shortcut,
                toolDescriptors: [],
                sampleResponse: sc.sampleResponse,
                sampleSchema: sc.sampleSchema,
                sampleCapturedAt: sc.sampleCapturedAt,
                fields: sc.fields,
                writes: []
            )
            if let idx = remoteEndpoints.firstIndex(where: { $0.id == sc.id }) {
                remoteEndpoints[idx] = ep
            } else {
                remoteEndpoints.append(ep)
            }
        }
    }

    public func syncStatesFromAppGroup() {
        for i in widgets.indices where !widgets[i].isLegacyFormat1 {
            if let disk = store.loadState(widgetId: widgets[i].id),
               disk != widgets[i].state,
               disk.updatedAt >= widgets[i].state.updatedAt {
                widgets[i].state = disk.reconciled(with: widgets[i].spec)
            }
        }
    }

    public func detectHomeScreenWidgets() {
        WidgetCenter.shared.getCurrentConfigurations { [weak self] result in
            if case .success(let infos) = result {
                let kinds = Set(infos.map(\.kind))
                var placedIds = Set<String>()
                for info in infos {
                    if let configIntent = info.widgetConfigurationIntent(of: WidgetConfigIntent.self),
                       let wid = configIntent.widget?.id,
                       !wid.isEmpty {
                        placedIds.insert(wid)
                    }
                }
                let finalIds = placedIds
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.detectedKinds = kinds
                    self.detectedHomeWidgetIds = finalIds
                    for i in self.widgets.indices {
                        self.widgets[i].detectedOnHomeScreen = finalIds.contains(self.widgets[i].id)
                    }
                }
            }
        }
    }

    public func isDetectedOnHomeScreen(_ widget: StudioWidget) -> Bool {
        detectedHomeWidgetIds.contains(widget.id) || widget.detectedOnHomeScreen
    }

    func persistChats(widgetId: String) {
        guard let ctx = modelContext, widgets.contains(where: { $0.id == widgetId }) else { return }
        let wid = widgetId
        if let rec = try? ctx.fetch(FetchDescriptor<WidgetRecord>(predicate: #Predicate { $0.id == wid })).first {
            let msgs = widgetChats[wid] ?? []
            rec.chatMessages = msgs.map { ChatMessageRecord(id: $0.id, role: $0.role, messageKind: $0.kind, text: $0.text, embeddedWidgetId: $0.widgetId, widget: rec) }
            try? ctx.save()
        }
    }

    public func addLedger(type: String, title: String, meta: String, delta: Int) {
        let entry = LedgerEntry(id: "l-\(UUID().uuidString.prefix(8))", type: type, title: title, meta: meta, delta: delta, date: Date())
        ledger.insert(entry, at: 0)
        guard let ctx = modelContext else { return }
        ctx.insert(CreditLedgerRecord(id: entry.id, eventType: type, title: title, subtitle: meta, deltaCredits: delta, createdAt: entry.date))
        try? ctx.save()
    }

    public func clearWidgetCache() {
        for w in widgets where !w.isLegacyFormat1 {
            store.saveState(w.state)
            store.saveSpec(w.spec)
        }
        reloadWidgets()
        toast = "Widget updated"
    }

    public func resetAppData() {
        for w in widgets { store.deleteWidgetFiles(widgetId: w.id) }
        for ep in remoteEndpoints {
            KeychainStore.delete(key: "source.secret.\(ep.id)")
            Self.defaults.removeObject(forKey: "mcpURL_\(ep.id)")
        }
        if let ctx = modelContext {
            let records = (try? ctx.fetch(FetchDescriptor<WidgetRecord>())) ?? []
            records.forEach {
                store.deleteWidgetFiles(widgetId: $0.id)
                ctx.delete($0)
            }
            let ledgers = (try? ctx.fetch(FetchDescriptor<CreditLedgerRecord>())) ?? []
            ledgers.forEach { ctx.delete($0) }
            let sources = (try? ctx.fetch(FetchDescriptor<DataSourceRecord>())) ?? []
            sources.forEach {
                KeychainStore.delete(key: "source.secret.\($0.id)")
                ctx.delete($0)
            }
            let mcps = (try? ctx.fetch(FetchDescriptor<RemoteMCPRecord>())) ?? []
            mcps.forEach {
                KeychainStore.delete(key: "source.secret.\($0.id)")
                Self.defaults.removeObject(forKey: "mcpURL_\($0.id)")
                ctx.delete($0)
            }
            let entry = CreditLedgerRecord(eventType: "grant", title: "+\(CreditCost.starterGrant) Free Starter Credits", subtitle: "Install · Welcome Bonus", deltaCredits: CreditCost.starterGrant)
            ctx.insert(entry)
            try? ctx.save()
        }
        widgets = []
        remoteEndpoints = []
        studioExcludedSourceIds = []
        syncSourcesIndex()
        Self.defaults.removeObject(forKey: "byok.providerConfigs")
        selectedBYOKProviderId = nil
        providers = SeedProviders.defaults()
        for pid in AIProviderID.allCases { KeychainStore.delete(key: pid.keychainKey) }
        aiConsentAccepted = false
        aiOfflineOnly = false
        refreshProviderConnectivity()
        Self.defaults.set(false, forKey: "nativeSource.health.enabled")
        refreshNativePermissionStates()
        specHistory = [:]
        studioMessages = []
        widgetChats = [:]
        draftWidgetId = nil
        detectedKinds = []
        detectedHomeWidgetIds = []
        appearance = .system
        mode = .credits
        credits = 0
        ledger = []
        DailyCallTracker.clearAll(defaults: Self.defaults)
        dailyCallsUsed = 0
        dailyCallCap = 20
        syncIndex()
        reloadWidgets()
        toast = "App data reset"
    }
}
