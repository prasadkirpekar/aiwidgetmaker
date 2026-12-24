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

    public func openEditSource(id: String) {
        guard let ep = remoteEndpoints.first(where: { $0.id == id }) else { return }
        addSourceForm = AddSourceFormData(
            editingId: ep.id,
            kind: ep.kind,
            label: ep.name,
            url: ep.url,
            authHeader: ep.authHeader,
            token: "",
            readOnly: ep.readOnly,
            testResult: ep.testStatus,
            toolDescriptors: ep.toolDescriptors,
            sampleResponse: ep.sampleResponse,
            sampleSchema: ep.sampleSchema,
            sampleCapturedAt: ep.sampleCapturedAt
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
        syncSourcesIndex()
        toast = "Saved data cleared"
    }

    public func removeRemoteEndpoint(id: String) {
        remoteEndpoints.removeAll { $0.id == id }
        studioExcludedSourceIds.remove(id)
        KeychainStore.delete(key: "source.secret.\(id)")
        Self.defaults.removeObject(forKey: "mcpURL_\(id)")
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
        let token = KeychainStore.read(key: "source.secret.\(id)")
        do {
            switch ep.kind {
            case .remoteMCP:
                let client = StreamableMCPClient()
                let tools = try await client.listTools(serverURL: ep.url, token: token)
                var sampleText: String?
                var samplePaths: [String] = []
                if let firstReadOnly = tools.first(where: { !$0.isWrite }) ?? tools.first,
                   let output = try? await client.callTool(descriptor: firstReadOnly, serverURL: ep.url, token: token, readOnly: ep.readOnly),
                   let data = output.data(using: .utf8),
                   let unwrapped = JSONPathExtractor.unwrapPayload(data: data),
                   let unwrappedData = try? JSONSerialization.data(withJSONObject: unwrapped),
                   let compacted = JSONSampleCompactor.compactAndDescribe(data: unwrappedData) {
                    sampleText = compacted.sample
                    samplePaths = compacted.paths
                }
                if let i = remoteEndpoints.firstIndex(where: { $0.id == id }) {
                    remoteEndpoints[i].tools = tools.map(\.name)
                    remoteEndpoints[i].toolDescriptors = tools
                    if let sampleText {
                        remoteEndpoints[i].sampleResponse = sampleText
                        remoteEndpoints[i].sampleSchema = samplePaths
                        remoteEndpoints[i].sampleCapturedAt = Date()
                    }
                    remoteEndpoints[i].testStatus = "Connected · \(tools.count) tools"
                    persistRemoteEndpointState(remoteEndpoints[i])
                    syncSourcesIndex()
                }
            case .restAPI:
                let (status, data) = try await RESTTokenClient().fetchData(urlString: ep.url, authHeader: ep.authHeader, token: token)
                if let i = remoteEndpoints.firstIndex(where: { $0.id == id }) {
                    if status == 401 || status == 403 {
                        remoteEndpoints[i].testStatus = "HTTP \(status) · Check the Keychain token and try again."
                    } else if let compacted = JSONSampleCompactor.compactAndDescribe(data: data) {
                        remoteEndpoints[i].sampleResponse = compacted.sample
                        remoteEndpoints[i].sampleSchema = compacted.paths
                        remoteEndpoints[i].sampleCapturedAt = Date()
                        remoteEndpoints[i].testStatus = "HTTP \(status) · Sampled \(compacted.paths.count) JSON fields"
                    } else {
                        remoteEndpoints[i].testStatus = "HTTP \(status) · Response received (\(data.count) bytes · read-only GET)"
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
                        let summarized = RSSFeedParser.summarize(feed)
                        remoteEndpoints[i].sampleResponse = summarized.summary
                        remoteEndpoints[i].sampleSchema = summarized.schema
                        remoteEndpoints[i].sampleCapturedAt = Date()
                        remoteEndpoints[i].testStatus = "HTTP \(status) · Parsed \(feed.items.count) RSS/Atom items"
                    } else {
                        remoteEndpoints[i].testStatus = "HTTP \(status) · Fetched (\(data.count) bytes — verify feed XML)"
                    }
                    persistRemoteEndpointState(remoteEndpoints[i])
                    syncSourcesIndex()
                }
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

        if let editId = f.editingId, let idx = remoteEndpoints.firstIndex(where: { $0.id == editId }) {
            if !f.token.isEmpty { KeychainStore.save(key: "source.secret.\(editId)", value: f.token) }
            let hasSavedToken = !f.token.isEmpty || KeychainStore.read(key: "source.secret.\(editId)") != nil
            remoteEndpoints[idx].name = resolvedLabel
            remoteEndpoints[idx].url = url
            remoteEndpoints[idx].authHeader = f.authHeader
            remoteEndpoints[idx].tokenMask = hasSavedToken ? "Saved securely on this iPhone" : "No token"
            remoteEndpoints[idx].readOnly = readOnly
            remoteEndpoints[idx].tools = f.toolDescriptors.map(\.name)
            remoteEndpoints[idx].toolDescriptors = f.toolDescriptors
            remoteEndpoints[idx].testStatus = f.testResult
            remoteEndpoints[idx].sampleResponse = f.sampleResponse
            remoteEndpoints[idx].sampleSchema = f.sampleSchema
            remoteEndpoints[idx].sampleCapturedAt = f.sampleCapturedAt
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
            toolDescriptors: f.toolDescriptors,
            sampleResponse: f.sampleResponse,
            sampleSchema: f.sampleSchema,
            sampleCapturedAt: f.sampleCapturedAt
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
                if let firstReadOnly = tools.first(where: { !$0.isWrite }) ?? tools.first,
                   let output = try? await client.callTool(descriptor: firstReadOnly, serverURL: url, token: token, readOnly: f.readOnly),
                   let data = output.data(using: .utf8),
                   let unwrapped = JSONPathExtractor.unwrapPayload(data: data),
                   let unwrappedData = try? JSONSerialization.data(withJSONObject: unwrapped),
                   let compacted = JSONSampleCompactor.compactAndDescribe(data: unwrappedData) {
                    addSourceForm.sampleResponse = compacted.sample
                    addSourceForm.sampleSchema = compacted.paths
                    addSourceForm.sampleCapturedAt = Date()
                }
                addSourceForm.testResult = "Connected · \(tools.count) tools"
            case .restAPI:
                let (status, data) = try await RESTTokenClient().fetchData(urlString: url, authHeader: f.authHeader, token: token)
                if status == 401 || status == 403 {
                    addSourceForm.testResult = "HTTP \(status) · Check the Keychain token and try again."
                } else if let compacted = JSONSampleCompactor.compactAndDescribe(data: data) {
                    addSourceForm.sampleResponse = compacted.sample
                    addSourceForm.sampleSchema = compacted.paths
                    addSourceForm.sampleCapturedAt = Date()
                    addSourceForm.testResult = "HTTP \(status) · Sampled \(compacted.paths.count) JSON fields"
                } else {
                    addSourceForm.testResult = "HTTP \(status) · Response received (\(data.count) bytes · read-only GET)"
                }
            case .rss:
                let (status, data) = try await RESTTokenClient().fetchData(urlString: url, authHeader: f.authHeader, token: token)
                if status == 401 || status == 403 {
                    addSourceForm.testResult = "HTTP \(status) · Check the Keychain token and try again."
                } else if let feed = RSSFeedParser.parse(data: data) {
                    let summarized = RSSFeedParser.summarize(feed)
                    addSourceForm.sampleResponse = summarized.summary
                    addSourceForm.sampleSchema = summarized.schema
                    addSourceForm.sampleCapturedAt = Date()
                    addSourceForm.testResult = "HTTP \(status) · Parsed \(feed.items.count) RSS/Atom items"
                } else {
                    addSourceForm.testResult = "HTTP \(status) · Fetched (\(data.count) bytes — verify feed XML)"
                }
            }
        } catch {
            addSourceForm.testResult = "Couldn't reach endpoint: \(FriendlyError.message(for: error)). Check URL, token, and network."
        }
    }

}
