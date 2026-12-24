import Foundation
import os
import UIKit
import SwiftData
import SharedKit

extension AppCoordinator {
    // MARK: Providers / sources

    public func saveProviderKey(providerId: String, key: String, endpoint: String? = nil) {
        let keychainKey = AIProviderID(rawValue: providerId)?.keychainKey ?? "byok.key.custom"
        var saveFailedStatus: OSStatus?
        if key.isEmpty {
            KeychainStore.delete(key: keychainKey)
        } else {
            let status = KeychainStore.saveStatus(key: keychainKey, value: key)
            if status != errSecSuccess { saveFailedStatus = status }
        }
        if let i = providers.firstIndex(where: { $0.providerId.rawValue == providerId }) {
            if let endpoint {
                let trimmedEndpoint = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedEndpoint.isEmpty { providers[i].endpoint = trimmedEndpoint }
            }
            providers[i].keyError = nil
            let hasUsableCredential = !key.isEmpty || (providers[i].providerId == .custom && !providers[i].endpoint.isEmpty)
            if saveFailedStatus == nil && hasUsableCredential {
                mode = .byok
                selectedBYOKProviderId = providers[i].providerId
            }
        }
        refreshProviderConnectivity()
        persistProviders()
        if let status = saveFailedStatus {
            toast = "Couldn't save your API key right now. Please try again."
            os_log("Keychain save failed with OSStatus %{public}d", log: .default, type: .error, status)
        } else {
            toast = "API key saved securely"
        }
    }

    public func removeProviderKey(providerId: String) {
        KeychainStore.delete(key: AIProviderID(rawValue: providerId)?.keychainKey ?? "byok.key.custom")
        if let i = providers.firstIndex(where: { $0.providerId.rawValue == providerId }) {
            providers[i].connected = false
            providers[i].availableModels = AIProviderConfig.seedModels(for: providers[i].providerId)
            providers[i].builderModel = AIProviderConfig.seedDefaultModel(for: providers[i].providerId)
            providers[i].lastTested = nil
            providers[i].keyError = nil
            providers[i].modelsLoadedAt = nil
        }
        refreshProviderConnectivity()
        if selectedBYOKProviderId?.rawValue == providerId {
            selectedBYOKProviderId = connectedProviders.first?.providerId
        }
        persistProviders()
        toast = "Key removed"
    }

    public func selectProviderModel(providerId: String, isBuilder: Bool, modelId: String) {
        guard let i = providers.firstIndex(where: { $0.providerId.rawValue == providerId }) else { return }
        if isBuilder {
            providers[i].builderModel = modelId
            let hasKey = KeychainStore.read(key: providers[i].providerId.keychainKey)?.isEmpty == false
            if providers[i].connected || hasKey || providers[i].providerId == .custom {
                mode = .byok
                selectedBYOKProviderId = providers[i].providerId
            }
        }
        persistProviders()
    }

    @MainActor
    public func testProviderKey(providerId: String) async {
        guard let i = providers.firstIndex(where: { $0.providerId.rawValue == providerId }) else { return }
        let p = providers[i]
        let relay = ProviderRelay()
        do {
            let result = try await relay.fetchModelsWithLatency(
                provider: p.providerId,
                customEndpoint: p.providerId == .custom ? p.endpoint : nil,
                fallbackModels: AIProviderConfig.seedModels(for: p.providerId)
            )
            providers[i].applyFetchedModels(result.models)
            providers[i].connected = true
            providers[i].keyError = nil
            providers[i].lastTested = "Connected · \(result.models.count) models · \(result.latencyMs)ms"
            mode = .byok
            selectedBYOKProviderId = providers[i].providerId
            persistProviders()
        } catch let e as ProviderRelayError {
            providers[i].keyError = e.errorDescription
            if case .invalidKey = e {
                providers[i].lastTested = nil
            }
            persistProviders()
        } catch {
            providers[i].keyError = FriendlyError.message(for: error)
            persistProviders()
        }
    }

    public func openAddSource(_ kind: RemoteSourceKind) {
        addSourceForm = .defaults(for: kind)
        activeSheet = .addSource(kind: kind)
    }

    func resolvedQueryParams(sourceId: String?, params: [RESTQueryParam]) -> [RESTQueryParam] {
        params.map { p in
            guard p.isSecret else { return p }
            if !p.value.isEmpty { return p }
            if let sid = sourceId, let stored = KeychainStore.read(key: "source.qparam.\(sid).\(p.id)") {
                return RESTQueryParam(id: p.id, name: p.name, value: stored, isSecret: true)
            }
            return p
        }
    }

    public func openEditSource(id: String) {
        guard let ep = remoteEndpoints.first(where: { $0.id == id }) else { return }
        let editableParams = ep.queryParams.map { p in
            p.isSecret ? RESTQueryParam(id: p.id, name: p.name, value: "", isSecret: true) : p
        }
        addSourceForm = AddSourceFormData(
            editingId: ep.id,
            kind: ep.kind,
            label: ep.name,
            url: ep.url,
            authHeader: ep.authHeader,
            httpMethod: ep.httpMethod,
            queryParams: editableParams,
            requestBody: ep.requestBody ?? "",
            token: "",
            readOnly: ep.readOnly,
            testResult: ep.testStatus,
            toolDescriptors: ep.toolDescriptors,
            sampleResponse: ep.sampleResponse,
            sampleSchema: ep.sampleSchema,
            sampleCapturedAt: ep.sampleCapturedAt,
            fields: ep.fields,
            writes: ep.writes
        )
        activeSheet = .addSource(kind: ep.kind)
    }

    public func toggleRemoteEndpoint(id: String, enabled: Bool) {
        guard let i = remoteEndpoints.firstIndex(where: { $0.id == id }) else { return }
        remoteEndpoints[i].enabled = enabled
        persistRemoteEndpointState(remoteEndpoints[i])
        syncSourcesIndex()
    }

    public func toggleRemoteEndpointReadOnly(id: String) {
        guard let i = remoteEndpoints.firstIndex(where: { $0.id == id }) else { return }
        remoteEndpoints[i].readOnly.toggle()
        persistRemoteEndpointState(remoteEndpoints[i])
        syncSourcesIndex()
    }

    public func clearEndpointSample(id: String) {
        guard let i = remoteEndpoints.firstIndex(where: { $0.id == id }) else { return }
        remoteEndpoints[i].sampleResponse = nil
        remoteEndpoints[i].sampleSchema = []
        remoteEndpoints[i].sampleCapturedAt = nil
        remoteEndpoints[i].fields = []
        remoteEndpoints[i].writes = []
        syncSourcesIndex()
        toast = "Saved data cleared"
    }

    public func removeRemoteEndpoint(id: String) {
        let removed = remoteEndpoints.first(where: { $0.id == id })
        let wasShortcut = removed?.kind == .shortcut
        if let removed {
            for p in removed.queryParams where p.isSecret {
                KeychainStore.delete(key: "source.qparam.\(id).\(p.id)")
            }
        }
        remoteEndpoints.removeAll { $0.id == id }
        studioExcludedSourceIds.remove(id)
        KeychainStore.delete(key: "source.secret.\(id)")
        Self.defaults.removeObject(forKey: "mcpURL_\(id)")
        if wasShortcut { store.deleteShortcutPayload(sourceId: id) }
        syncSourcesIndex()
        guard let ctx = modelContext else { return }
        if let ds = try? ctx.fetch(FetchDescriptor<DataSourceRecord>(predicate: #Predicate { $0.id == id })).first {
            ctx.delete(ds)
        }
        if let mcp = try? ctx.fetch(FetchDescriptor<RemoteMCPRecord>(predicate: #Predicate { $0.id == id })).first {
            ctx.delete(mcp)
        }
        try? ctx.save()
    }

    func persistRemoteEndpointState(_ ep: RemoteEndpoint) {
        guard let ctx = modelContext else { return }
        let id = ep.id
        if ep.kind == .remoteMCP {
            if let mcp = try? ctx.fetch(FetchDescriptor<RemoteMCPRecord>(predicate: #Predicate { $0.id == id })).first {
                mcp.isEnabled = ep.enabled
                mcp.readOnly = ep.readOnly
                mcp.lastTestSummary = ep.testStatus
                mcp.discoveredToolsJSON = (try? JSONEncoder().encode(ep.tools)) ?? mcp.discoveredToolsJSON
                try? ctx.save()
            }
        } else if let ds = try? ctx.fetch(FetchDescriptor<DataSourceRecord>(predicate: #Predicate { $0.id == id })).first {
            ds.isEnabled = ep.enabled
            ds.readOnly = ep.readOnly
            ds.lastTestSummary = ep.testStatus
            try? ctx.save()
        }
    }

    public func testRemoteEndpoint(id: String) async {
        guard let ep = remoteEndpoints.first(where: { $0.id == id }) else { return }
        if ep.kind == .shortcut {
            if let data = store.loadShortcutPayload(sourceId: ep.id) {
                let inferred = DataSourceFieldInferrer.inferLocally(kind: .shortcut, data: data, rssFeed: nil, tools: [], readOnly: true)
                if let i = remoteEndpoints.firstIndex(where: { $0.id == id }) {
                    remoteEndpoints[i].sampleResponse = inferred.compactSample
                    remoteEndpoints[i].fields = inferred.fields
                    remoteEndpoints[i].sampleSchema = inferred.fields.map { "\($0.name) (\($0.type.rawValue))" }
                    remoteEndpoints[i].testStatus = "Updated · \(inferred.fields.count) fields"
                    syncSourcesIndex()
                }
            }
            return
        }
        let token = KeychainStore.read(key: "source.secret.\(id)")
        do {
            switch ep.kind {
            case .remoteMCP:
                let client = StreamableMCPClient()
                let tools = try await client.listTools(serverURL: ep.url, token: token)
                var rawSampleData: Data?
                if let firstReadOnly = tools.first(where: { !$0.isWrite }) ?? tools.first,
                   let output = try? await client.callTool(descriptor: firstReadOnly, serverURL: ep.url, token: token, readOnly: ep.readOnly),
                   let data = output.data(using: .utf8) {
                    rawSampleData = data
                }
                let inferred = DataSourceFieldInferrer.inferLocally(
                    kind: .remoteMCP,
                    data: rawSampleData,
                    rssFeed: nil,
                    tools: tools,
                    readOnly: ep.readOnly
                )
                if let i = remoteEndpoints.firstIndex(where: { $0.id == id }) {
                    remoteEndpoints[i].tools = tools.map(\.name)
                    remoteEndpoints[i].toolDescriptors = tools
                    remoteEndpoints[i].sampleResponse = inferred.compactSample.isEmpty ? nil : inferred.compactSample
                    remoteEndpoints[i].fields = inferred.fields
                    remoteEndpoints[i].writes = inferred.writes
                    remoteEndpoints[i].sampleSchema = inferred.fields.map { "\($0.name) (\($0.type.rawValue))" }
                    remoteEndpoints[i].sampleCapturedAt = Date()
                    remoteEndpoints[i].testStatus = "Connected · \(tools.count) tools · \(inferred.fields.count) fields"
                    persistRemoteEndpointState(remoteEndpoints[i])
                    syncSourcesIndex()
                }
            case .restAPI:
                let params = resolvedQueryParams(sourceId: ep.id, params: ep.queryParams)
                let (status, data) = try await RESTTokenClient().fetchData(
                    urlString: ep.url,
                    authHeader: ep.authHeader,
                    token: token,
                    httpMethod: ep.httpMethod,
                    queryParams: params,
                    requestBody: ep.requestBody
                )
                if let i = remoteEndpoints.firstIndex(where: { $0.id == id }) {
                    if status == 401 || status == 403 {
                        remoteEndpoints[i].testStatus = "HTTP \(status) · Check the Keychain token and try again."
                    } else {
                        let inferred = DataSourceFieldInferrer.inferLocally(kind: .restAPI, data: data, rssFeed: nil, tools: [], readOnly: ep.readOnly)
                        if !inferred.fields.isEmpty {
                            remoteEndpoints[i].sampleResponse = inferred.compactSample
                            remoteEndpoints[i].fields = inferred.fields
                            remoteEndpoints[i].sampleSchema = inferred.fields.map { "\($0.name) (\($0.type.rawValue))" }
                            remoteEndpoints[i].sampleCapturedAt = Date()
                            remoteEndpoints[i].testStatus = "HTTP \(status) · Sampled \(inferred.fields.count) fields (\(ep.httpMethod))"
                        } else {
                            remoteEndpoints[i].testStatus = "HTTP \(status) · Response received (\(data.count) bytes · \(ep.httpMethod))"
                        }
                    }
                    persistRemoteEndpointState(remoteEndpoints[i])
                    syncSourcesIndex()
                }
            case .rss:
                let (status, data) = try await RESTTokenClient().fetchData(urlString: ep.url, authHeader: ep.authHeader, token: token)
                if let i = remoteEndpoints.firstIndex(where: { $0.id == id }) {
                    if status == 401 || status == 403 {
                        remoteEndpoints[i].testStatus = "HTTP \(status) · Check the Keychain token and try again."
                    } else if let feed = RSSFeedParser.parse(data: data) {
                        let inferred = DataSourceFieldInferrer.inferLocally(kind: .rss, data: data, rssFeed: feed, tools: [], readOnly: true)
                        remoteEndpoints[i].sampleResponse = inferred.compactSample
                        remoteEndpoints[i].fields = inferred.fields
                        remoteEndpoints[i].sampleSchema = inferred.fields.map { "\($0.name) (\($0.type.rawValue))" }
                        remoteEndpoints[i].sampleCapturedAt = Date()
                        remoteEndpoints[i].testStatus = "HTTP \(status) · Parsed \(feed.items.count) RSS/Atom items"
                    } else {
                        remoteEndpoints[i].testStatus = "HTTP \(status) · Fetched (\(data.count) bytes — verify feed XML)"
                    }
                    persistRemoteEndpointState(remoteEndpoints[i])
                    syncSourcesIndex()
                }
            case .shortcut:
                break
            }
        } catch {
            if let i = remoteEndpoints.firstIndex(where: { $0.id == id }) {
                remoteEndpoints[i].testStatus = "Couldn't connect: \(error)."
                persistRemoteEndpointState(remoteEndpoints[i])
            }
        }
    }

    public func saveAddSource() {
        let f = addSourceForm
        let label = f.label.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = f.url.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedLabel = label.isEmpty ? f.kind.rawValue : label
        let readOnly = f.kind == .rss ? true : f.readOnly
        let cleanedFields = CustomSourceFieldMapping.dedupe(f.fields)
        let cleanedWrites: [SourceManifestWrite] = readOnly ? [] : f.writes
        let schemaSummary = cleanedFields.isEmpty
            ? f.sampleSchema
            : cleanedFields.filter(\.enabled).map { "\($0.name) (\($0.type.rawValue))" }
        let normalizedMethod = f.kind == .restAPI ? f.httpMethod.uppercased() : "GET"
        let trimmedBody = f.requestBody.trimmingCharacters(in: .whitespacesAndNewlines)
        let bodyToStore: String? = (f.kind == .restAPI && normalizedMethod != "GET" && !trimmedBody.isEmpty) ? trimmedBody : nil
        let validParams = f.kind == .restAPI
            ? f.queryParams.filter { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            : []

        if let editId = f.editingId, let idx = remoteEndpoints.firstIndex(where: { $0.id == editId }) {
            if !f.token.isEmpty { KeychainStore.save(key: "source.secret.\(editId)", value: f.token) }
            let previousSecretIds = Set(remoteEndpoints[idx].queryParams.filter(\.isSecret).map(\.id))
            let newSecretIds = Set(validParams.filter(\.isSecret).map(\.id))
            for removedId in previousSecretIds.subtracting(newSecretIds) {
                KeychainStore.delete(key: "source.qparam.\(editId).\(removedId)")
            }
            for p in validParams where p.isSecret && !p.value.isEmpty {
                KeychainStore.save(key: "source.qparam.\(editId).\(p.id)", value: p.value)
            }
            let sanitizedParams = validParams.map { p in
                RESTQueryParam(
                    id: p.id,
                    name: p.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    value: p.isSecret ? "" : p.value,
                    isSecret: p.isSecret
                )
            }
            let hasSavedToken = !f.token.isEmpty || KeychainStore.read(key: "source.secret.\(editId)") != nil
            remoteEndpoints[idx].name = resolvedLabel
            remoteEndpoints[idx].url = url
            remoteEndpoints[idx].authHeader = f.authHeader
            remoteEndpoints[idx].httpMethod = normalizedMethod
            remoteEndpoints[idx].queryParams = sanitizedParams
            remoteEndpoints[idx].requestBody = bodyToStore
            remoteEndpoints[idx].tokenMask = hasSavedToken ? "Saved securely on this iPhone" : "No token"
            remoteEndpoints[idx].readOnly = readOnly
            remoteEndpoints[idx].tools = f.toolDescriptors.map(\.name)
            remoteEndpoints[idx].toolDescriptors = f.toolDescriptors
            remoteEndpoints[idx].testStatus = f.testResult
            remoteEndpoints[idx].sampleResponse = f.sampleResponse
            remoteEndpoints[idx].sampleSchema = schemaSummary
            remoteEndpoints[idx].sampleCapturedAt = f.sampleCapturedAt
            remoteEndpoints[idx].fields = cleanedFields
            remoteEndpoints[idx].writes = cleanedWrites
            if f.kind == .remoteMCP { Self.defaults.set(url, forKey: "mcpURL_\(editId)") }
            if let ctx = modelContext {
                if f.kind == .remoteMCP,
                   let mcp = try? ctx.fetch(FetchDescriptor<RemoteMCPRecord>(predicate: #Predicate { $0.id == editId })).first {
                    mcp.label = resolvedLabel
                    mcp.serverURL = url
                    mcp.authHeader = f.authHeader
                    mcp.readOnly = readOnly
                    mcp.lastTestSummary = f.testResult
                    mcp.discoveredToolsJSON = (try? JSONEncoder().encode(f.toolDescriptors.map(\.name))) ?? mcp.discoveredToolsJSON
                } else if let ds = try? ctx.fetch(FetchDescriptor<DataSourceRecord>(predicate: #Predicate { $0.id == editId })).first {
                    ds.label = resolvedLabel
                    ds.endpointURL = url
                    ds.authHeader = f.authHeader
                    ds.readOnly = readOnly
                    ds.lastTestSummary = f.testResult
                }
                try? ctx.save()
            }
            syncSourcesIndex()
            activeSheet = nil
            toast = "\(f.kind.rawValue) updated"
            return
        }

        let id = "src_" + UUID().uuidString.prefix(8).lowercased()
        if !f.token.isEmpty { KeychainStore.save(key: "source.secret.\(id)", value: f.token) }
        for p in validParams where p.isSecret && !p.value.isEmpty {
            KeychainStore.save(key: "source.qparam.\(id).\(p.id)", value: p.value)
        }
        let sanitizedParams = validParams.map { p in
            RESTQueryParam(
                id: p.id,
                name: p.name.trimmingCharacters(in: .whitespacesAndNewlines),
                value: p.isSecret ? "" : p.value,
                isSecret: p.isSecret
            )
        }
        remoteEndpoints.append(RemoteEndpoint(
            id: id,
            name: resolvedLabel,
            url: url,
            authHeader: f.authHeader,
            tokenMask: f.token.isEmpty ? "No token" : "Saved securely on this iPhone",
            readOnly: readOnly,
            enabled: true,
            tools: f.toolDescriptors.map(\.name),
            testStatus: f.testResult,
            kind: f.kind,
            httpMethod: normalizedMethod,
            queryParams: sanitizedParams,
            requestBody: bodyToStore,
            toolDescriptors: f.toolDescriptors,
            sampleResponse: f.sampleResponse,
            sampleSchema: schemaSummary,
            sampleCapturedAt: f.sampleCapturedAt,
            fields: cleanedFields,
            writes: cleanedWrites
        ))
        if f.kind == .remoteMCP { Self.defaults.set(url, forKey: "mcpURL_\(id)") }
        if let ctx = modelContext {
            if f.kind == .remoteMCP {
                let encodedTools = (try? JSONEncoder().encode(f.toolDescriptors.map(\.name))) ?? Data()
                ctx.insert(RemoteMCPRecord(id: id, label: resolvedLabel, serverURL: url, authHeader: f.authHeader, keychainKeyRef: "source.secret.\(id)", readOnly: readOnly, isEnabled: true, discoveredToolsJSON: encodedTools, lastTestSummary: f.testResult))
            } else {
                ctx.insert(DataSourceRecord(id: id, kind: f.kind.rawValue, label: resolvedLabel, endpointURL: url, authHeader: f.authHeader, keychainKeyRef: "source.secret.\(id)", readOnly: readOnly, isEnabled: true, lastTestSummary: f.testResult))
            }
            try? ctx.save()
        }
        syncSourcesIndex()
        activeSheet = nil
        toast = "\(f.kind.rawValue) saved"
    }

    public func testAddSourceForm() async {
        let f = addSourceForm
        let url = f.url.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = f.token.isEmpty ? f.editingId.flatMap { KeychainStore.read(key: "source.secret.\($0)") } : f.token
        do {
            switch f.kind {
            case .remoteMCP:
                let client = StreamableMCPClient()
                let tools = try await client.listTools(serverURL: url, token: token)
                addSourceForm.toolDescriptors = tools
                var rawData: Data?
                if let firstReadOnly = tools.first(where: { !$0.isWrite }) ?? tools.first,
                   let output = try? await client.callTool(descriptor: firstReadOnly, serverURL: url, token: token, readOnly: f.readOnly),
                   let data = output.data(using: .utf8) {
                    rawData = data
                }
                let inferred = DataSourceFieldInferrer.inferLocally(
                    kind: .remoteMCP,
                    data: rawData,
                    rssFeed: nil,
                    tools: tools,
                    readOnly: f.readOnly
                )
                addSourceForm.sampleResponse = inferred.compactSample.isEmpty ? nil : inferred.compactSample
                addSourceForm.fields = inferred.fields
                addSourceForm.writes = inferred.writes
                addSourceForm.sampleSchema = inferred.fields.map { "\($0.name) (\($0.type.rawValue))" }
                addSourceForm.sampleCapturedAt = Date()
                addSourceForm.testResult = "Connected · \(tools.count) tools · \(inferred.fields.count) fields"
                if aiConsentAccepted && HostedCreditsAIClient.isSignedIn && !inferred.compactSample.isEmpty {
                    await refineAddSourceFieldsWithAI(silent: true)
                }
            case .restAPI:
                let params = resolvedQueryParams(sourceId: f.editingId, params: f.queryParams)
                let (status, data) = try await RESTTokenClient().fetchData(
                    urlString: url,
                    authHeader: f.authHeader,
                    token: token,
                    httpMethod: f.httpMethod,
                    queryParams: params,
                    requestBody: f.requestBody
                )
                if status == 401 || status == 403 {
                    addSourceForm.testResult = "HTTP \(status) · Check the Keychain token and try again."
                } else {
                    let inferred = DataSourceFieldInferrer.inferLocally(kind: .restAPI, data: data, rssFeed: nil, tools: [], readOnly: f.readOnly)
                    if !inferred.fields.isEmpty {
                        addSourceForm.sampleResponse = inferred.compactSample
                        addSourceForm.fields = inferred.fields
                        addSourceForm.writes = []
                        addSourceForm.sampleSchema = inferred.fields.map { "\($0.name) (\($0.type.rawValue))" }
                        addSourceForm.sampleCapturedAt = Date()
                        addSourceForm.testResult = "HTTP \(status) · Sampled \(inferred.fields.count) fields (\(f.httpMethod.uppercased()))"
                        if aiConsentAccepted && HostedCreditsAIClient.isSignedIn && !inferred.compactSample.isEmpty {
                            await refineAddSourceFieldsWithAI(silent: true)
                        }
                    } else {
                        addSourceForm.testResult = "HTTP \(status) · Response received (\(data.count) bytes · \(f.httpMethod.uppercased()))"
                    }
                }
            case .rss:
                let (status, data) = try await RESTTokenClient().fetchData(urlString: url, authHeader: f.authHeader, token: token)
                if status == 401 || status == 403 {
                    addSourceForm.testResult = "HTTP \(status) · Check the Keychain token and try again."
                } else if let feed = RSSFeedParser.parse(data: data) {
                    let inferred = DataSourceFieldInferrer.inferLocally(kind: .rss, data: data, rssFeed: feed, tools: [], readOnly: true)
                    addSourceForm.sampleResponse = inferred.compactSample
                    addSourceForm.fields = inferred.fields
                    addSourceForm.writes = []
                    addSourceForm.sampleSchema = inferred.fields.map { "\($0.name) (\($0.type.rawValue))" }
                    addSourceForm.sampleCapturedAt = Date()
                    addSourceForm.testResult = "HTTP \(status) · Parsed \(feed.items.count) RSS/Atom items"
                } else {
                    addSourceForm.testResult = "HTTP \(status) · Fetched (\(data.count) bytes — verify feed XML)"
                }
            case .shortcut:
                break
            }
        } catch {
            addSourceForm.testResult = "Couldn't reach endpoint: \(FriendlyError.message(for: error)). Check URL, token, and network."
        }
    }

    @MainActor
    public func refineAddSourceFieldsWithAI(silent: Bool = false) async {
        if !aiConsentAccepted {
            if !silent { activeSheet = .consent }
            return
        }
        guard HostedCreditsAIClient.isSignedIn else {
            if !silent { toast = "Sign in with Apple to auto-name fields with AI." }
            return
        }
        let sample = addSourceForm.sampleResponse ?? ""
        guard !sample.isEmpty || !addSourceForm.toolDescriptors.isEmpty else {
            if !silent { toast = "Test the endpoint first to capture a sample." }
            return
        }
        do {
            let inferred = try await WidgetGenerationClient().inferSource(
                kind: addSourceForm.kind,
                name: addSourceForm.label,
                sample: sample,
                tools: addSourceForm.toolDescriptors,
                readOnly: addSourceForm.readOnly
            )
            if !inferred.fields.isEmpty {
                let enabledByPath = Dictionary(uniqueKeysWithValues: addSourceForm.fields.map { ($0.path, $0.enabled) })
                addSourceForm.fields = CustomSourceFieldMapping.dedupe(inferred.fields.map { f in
                    CustomSourceFieldMapping(
                        name: f.name,
                        type: f.type,
                        path: f.path,
                        tool: f.tool,
                        samplePreview: f.samplePreview,
                        enabled: enabledByPath[f.path] ?? true
                    )
                })
                addSourceForm.writes = addSourceForm.readOnly ? [] : inferred.writes
                addSourceForm.sampleSchema = addSourceForm.fields.filter(\.enabled).map { "\($0.name) (\($0.type.rawValue))" }
                if let suggested = inferred.suggestedName, !suggested.isEmpty,
                   (addSourceForm.label.isEmpty || addSourceForm.label.hasPrefix("My ")) {
                    addSourceForm.label = suggested
                }
                if !silent { toast = "Renamed \(addSourceForm.fields.count) fields with AI" }
            }
        } catch {
            if !silent { toast = "Couldn't reach AI — keeping local field names." }
        }
    }

}
