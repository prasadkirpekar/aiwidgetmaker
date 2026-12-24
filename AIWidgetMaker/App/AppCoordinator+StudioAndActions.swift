import Foundation
import os
import UIKit
import SwiftData
import SharedKit

extension AppCoordinator {
    // MARK: Studio

    public func currentStudioMessages() -> [ChatMsg] {
        if let id = draftWidgetId, let msgs = widgetChats[id], !msgs.isEmpty { return msgs }
        return studioMessages
    }
    func appendStudioMessage(_ msg: ChatMsg) {
        if let id = draftWidgetId, widgetChats[id] != nil {
            widgetChats[id]?.append(msg); persistChats(widgetId: id)
        } else {
            studioMessages.append(msg)
        }
    }

    public func submitStudioPrompt(_ raw: String) {
        guard !generating else { return }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { toast = "Describe what you want to build or change"; return }
        if !aiConsentAccepted && !aiOfflineOnly {
            pendingStudioPrompt = text
            activeSheet = .consent
            return
        }
        if mode == .byok && !aiOfflineOnly && !hasConnectedBYOK() {
            toast = "Add an API key in Settings first"
            path.append(.byokProvider(providerId: "anthropic"))
            return
        }
        if mode == .credits && !aiOfflineOnly && !isSignedInWithApple {
            pendingStudioPrompt = text
            activeSheet = .appleSignIn(resumePaywall: false)
            return
        }
        let isEditingDraft = draftWidgetId != nil && widgets.contains(where: { $0.id == draftWidgetId })
        let requiredCredits = CreditCost.cost(tier: .builder, mode: .credits, isEdit: isEditingDraft)
        if mode == .credits && credits < requiredCredits {
            let costNote = isEditingDraft
                ? "editing uses \(CreditCost.edit) credit"
                : "building a new widget uses \(CreditCost.newBuild) credits (edits use \(CreditCost.edit) credit)"
            appendStudioMessage(ChatMsg(role: "assistant",
                text: "You have \(credits) Widget AI \(credits == 1 ? "credit" : "credits") remaining — \(costNote). Buy a credit pack or connect your own API key to continue.",
                kind: "nocredits", widgetId: draftWidgetId))
            return
        }
        appendStudioMessage(ChatMsg(role: "user", text: text))
        studioPrompt = ""
        generating = true
        genStep = 0
        if !aiOfflineOnly, mode == .byok, let p = activeProviderWithKey() {
            let modelLabel = p.builderModel.isEmpty ? p.providerId.displayName : p.builderModel
            generatingDetail = "Sending prompt to \(modelLabel)…"
        } else if !aiOfflineOnly, mode == .credits, HostedCreditsAIClient().isConfigured {
            generatingDetail = "Sending prompt to Widget AI…"
        } else {
            generatingDetail = "Compiling widget locally…"
        }
        let editingId = draftWidgetId
        Task { @MainActor in
            await self.finishStudioBuild(prompt: text, editingId: editingId)
        }
    }

    public var enabledStudioSources: [(id: String, name: String, kind: String)] {
        let natives = nativeSources.filter(\.enabled).map { (id: $0.id, name: $0.name, kind: "On-Device") }
        guard FeatureFlags.remoteDataSourcesAndMCP else { return natives }
        let remotes = remoteEndpoints.filter(\.enabled).map { (id: $0.id, name: $0.name.isEmpty ? $0.url : $0.name, kind: $0.kind.rawValue) }
        return natives + remotes
    }

    public func toggleStudioSource(id: String) {
        if studioExcludedSourceIds.contains(id) {
            studioExcludedSourceIds.remove(id)
        } else {
            studioExcludedSourceIds.insert(id)
        }
    }

    public func buildStudioSourceContext() -> [String] {
        var lines: [String] = ["Local Storage (built-in interactive counters/checklists)"]
        for src in nativeSources where src.enabled && !studioExcludedSourceIds.contains(src.id) {
            switch src.id {
            case "ns-cal":
                lines.append("Apple Calendar & Reminders [sourceType=eventKit]: keys=meetingTitle,inMinutes,meetingTime,meetingLocation,eventTitles,reminderTitles,eventCount,reminderCount,meetingTimestamp")
            case "ns-health":
                lines.append("Apple Health [sourceType=healthKit]: keys=steps,activeKcal,stepGoal,stepGoalPct,stepsLabel,kcalLabel,headline,kicker,bullets")
            case "ns-weather":
                lines.append("Weather Forecast [sourceType=openMeteo]: keys=tempF,tempC,windMph,precipProb,uvIndex,condition,tempLabel,summaryLine,bestHourLabel,hourlyTemps,hourlyLabels")
            default:
                break
            }
        }
        guard FeatureFlags.remoteDataSourcesAndMCP else { return lines }
        for ep in remoteEndpoints where ep.enabled && !studioExcludedSourceIds.contains(ep.id) {
            let name = ep.name.isEmpty ? ep.url : ep.name
            switch ep.kind {
            case .restAPI:
                var desc = "REST API '\(name)' [sourceType=restToken, sourceId=\"\(ep.id)\", url=\(ep.url)]"
                if !ep.sampleSchema.isEmpty {
                    desc += " schema=[\(ep.sampleSchema.prefix(12).joined(separator: ", "))]"
                }
                if let sample = ep.sampleResponse, !sample.isEmpty {
                    desc += " sample=\(String(sample.prefix(1200)))"
                }
                lines.append(desc)
            case .rss:
                var desc = "RSS Feed '\(name)' [sourceType=restToken, sourceId=\"\(ep.id)\", url=\(ep.url), keys=rss.feedTitle|rss.latestTitle|rss.latestDate|rss.latestLink|rss.latestImage|rss.titles|rss.count]"
                if let sample = ep.sampleResponse, !sample.isEmpty {
                    desc += " preview=\(String(sample.prefix(600)))"
                }
                lines.append(desc)
            case .remoteMCP:
                let toolList = (ep.toolDescriptors.isEmpty ? ep.tools.map { MCPToolDescriptor(name: $0) } : ep.toolDescriptors)
                    .prefix(10)
                    .map { t in
                        let ro = t.isWrite ? "write" : "read"
                        let d = t.description.map { ": \($0.prefix(60))" } ?? ""
                        return "\(t.name)(\(ro)\(d))"
                    }
                    .joined(separator: ", ")
                var desc = "Remote MCP '\(name)' [sourceType=remoteMCP, sourceId=\"\(ep.id)\", url=\(ep.url), readOnly=\(ep.readOnly), tools=[\(toolList)]]"
                if !ep.sampleSchema.isEmpty {
                    desc += " schema=[\(ep.sampleSchema.prefix(10).joined(separator: ", "))]"
                }
                if let sample = ep.sampleResponse, !sample.isEmpty {
                    desc += " sample=\(String(sample.prefix(900)))"
                }
                lines.append(desc)
            }
        }
        return lines
    }

    @MainActor
    public func refreshWidgetLiveData(_ widgetId: String) async {
        guard let idx = widgets.firstIndex(where: { $0.id == widgetId }) else { return }
        let w = widgets[idx]
        let sourcesSnapshot = remoteEndpoints.map { ep in
            SharedDataSourceConfig(
                id: ep.id, kind: ep.kind, name: ep.name, url: ep.url, authHeader: ep.authHeader,
                readOnly: ep.readOnly, enabled: ep.enabled,
                tools: ep.toolDescriptors.isEmpty ? ep.tools.map { MCPToolDescriptor(name: $0) } : ep.toolDescriptors,
                sampleResponse: ep.sampleResponse, sampleSchema: ep.sampleSchema, sampleCapturedAt: ep.sampleCapturedAt
            )
        }
        let refreshed = await WidgetDataRefresher().refresh(spec: w.spec, snapshot: w.snapshot, isWidgetExtension: false, sources: sourcesSnapshot)
        if refreshed.snapshot != w.snapshot {
            applySnapshot(refreshed.snapshot, toWidgetId: w.id)
        } else if WidgetDataRefresher.hasMediaNodes(in: w.spec) {
            reloadWidgets()
        }
    }

    @MainActor
    public func refreshAllBoundWidgets() async {
        let targets = widgets.filter { w in
            w.spec.dataSourceBindings.contains { $0.sourceType != .local } || WidgetDataRefresher.hasMediaNodes(in: w.spec)
        }
        for w in targets {
            await refreshWidgetLiveData(w.id)
        }
    }

    @MainActor
    func finishStudioBuild(prompt: String, editingId: String?) async {
        defer {
            generating = false
            generatingDetail = ""
        }
        let existing = editingId.flatMap { wid in widgets.first(where: { $0.id == wid }) }
        do {
            let built: WidgetBuildResult
            let available = buildStudioSourceContext()
            let onPhase: @Sendable (Int, String?) -> Void = { step, detail in
                Task { @MainActor [weak self] in
                    self?.genStep = step
                    if let detail { self?.generatingDetail = detail }
                }
            }
            if !aiOfflineOnly, mode == .byok, let prov = activeProviderWithKey() {
                let client = DirectBYOKAIClient(provider: prov)
                built = try await client.buildOrEditWidget(prompt: prompt, currentSpec: existing?.spec, availableSources: available, onPhase: onPhase)
                try spend(tier: .builder, title: existing == nil ? "Built widget (Own Key)" : "Edited \"\(existing!.title)\" (Own Key)")
            } else if !aiOfflineOnly, mode == .credits, HostedCreditsAIClient().isConfigured {
                let beforeBalance = credits
                let client = HostedCreditsAIClient()
                built = try await client.buildOrEditWidget(prompt: prompt, currentSpec: existing?.spec, availableSources: available, onPhase: onPhase)
                // Server already deducted credits atomically in D1 — sync authoritative balance.
                credits = AppGroupStore.defaults.integer(forKey: "credits.balance")
                let expectedCost = CreditCost.cost(tier: .builder, mode: .credits, isEdit: existing != nil)
                let actualSpent = beforeBalance > credits ? (beforeBalance - credits) : expectedCost
                dailyCallsUsed += 1
                DailyCallTracker.record()
                addLedger(
                    type: "build",
                    title: existing == nil ? "Built widget" : "Edited \"\(existing!.title)\"",
                    meta: "Just now · Widget AI",
                    delta: -actualSpent
                )
            } else {
                // Offline / unconfigured-proxy deterministic build (Simulator & Airplane Mode).
                genStep = 1
                generatingDetail = "Putting your widget together…"
                built = try LocalWidgetCompiler.compile(prompt: prompt, currentSpec: existing?.spec)
                // The local compiler makes no AI request and must not consume credits
                // or increment the AI call counter.
            }
            genStep = 2
            generatingDetail = "Finishing your preview…"
            await Task.yield()
            var spec = built.spec
            let lower = prompt.lowercased()
            if FeatureFlags.remoteDataSourcesAndMCP && (lower.contains("5m") || lower.contains("5 min") || lower.contains("interval") || lower.contains("timeline")) {
                pendingEscalation = true
            }
            let targetWidgetId: String
            if let existing, let idx = widgets.firstIndex(where: { $0.id == existing.id }) {
                var history = specHistory[existing.id] ?? []
                history.append(existing.spec)
                if history.count > 5 { history.removeFirst(history.count - 5) }
                specHistory[existing.id] = history

                var w = widgets[idx]
                spec.id = existing.id
                if spec.preferredFamily == .small && Self.specRequiresMediumOrLarger(spec) {
                    spec.preferredFamily = .medium
                    if (spec.layout == nil || spec.layout == .custom), let slots = spec.slots, !slots.isEmpty {
                        spec.layout = .heroMetric
                    }
                } else if let prevFamily = existing.spec.preferredFamily,
                          !Self.promptRequestsFamilyChange(prompt),
                          !(prevFamily == .small && Self.specRequiresMediumOrLarger(spec)) {
                    spec.preferredFamily = prevFamily
                }
                w.spec = spec
                if let patch = built.initialSnapshot {
                    // Apply updated snapshot keys on both snapshotPatch AND full structural edits
                    // so stale numbers (e.g. old goal/remaining counts) don't linger next to new UI.
                    applySnapshotPatch(from: patch, into: &w.snapshot)
                }
                SnapshotMutator.refreshDerivedLabels(&w.snapshot)
                widgets[idx] = w
                targetWidgetId = existing.id
                persistWidget(w)
                appendStudioMessage(ChatMsg(role: "assistant", text: "Updated \"\(spec.title)\". Keep chatting to tweak it, or tap the paintbrush icon to customize style & content.", widgetId: existing.id))
            } else {
                if spec.id.isEmpty || widgets.contains(where: { $0.id == spec.id }) {
                    spec.id = "w-custom-" + UUID().uuidString.prefix(8).lowercased()
                }
                var snap = built.initialSnapshot ?? LocalWidgetCompiler.defaultSnapshot(for: spec, prompt: prompt)
                snap.widgetId = spec.id
                SnapshotMutator.refreshDerivedLabels(&snap)
                let w = StudioWidget(spec: spec, snapshot: snap, detectedOnHomeScreen: false)
                widgets.insert(w, at: 0)
                draftWidgetId = spec.id
                targetWidgetId = spec.id
                var msgs = studioMessages
                msgs.append(ChatMsg(role: "assistant", text: "Built \"\(spec.title)\". Tap the paintbrush icon at the top to customize colors, fonts & content, or ask me to adjust it below.", widgetId: spec.id))
                widgetChats[spec.id] = msgs
                studioMessages = []
                persistWidget(w); persistChats(widgetId: spec.id)
            }
            if spec.dataSourceBindings.contains(where: { $0.sourceType != .local }) || WidgetDataRefresher.hasMediaNodes(in: spec) {
                generatingDetail = "Loading live data…"
                await refreshWidgetLiveData(targetWidgetId)
            }
            reloadWidgets()
            let needsSource = (FeatureFlags.remoteDataSourcesAndMCP && lower.contains("mcp"))
                ? "your Remote MCP server"
                : ((lower.contains("reminder") && nativeSources.first(where: { $0.id == "ns-cal" })?.enabled == false) ? "Apple Calendar & Reminders" : nil)
            if let needsSource { activeSheet = .widgetAccess(sourceName: needsSource) }
            else if !pendingEscalation { toast = "Your widget is ready!" }
        } catch AIServiceError.signInRequired {
            isSignedInWithApple = false
            credits = 0
            pendingStudioPrompt = prompt
            activeSheet = .appleSignIn(resumePaywall: false)
        } catch {
            appendStudioMessage(ChatMsg(role: "assistant", text: "Couldn't build that widget — \(FriendlyError.message(for: error)) Your existing widget wasn't changed, or you can pick one from Templates.", widgetId: editingId))
        }
    }

    public func acceptConsent() {
        aiConsentAccepted = true
        aiOfflineOnly = false
        activeSheet = nil
        if let pending = pendingStudioPrompt {
            pendingStudioPrompt = nil
            submitStudioPrompt(pending)
        }
    }

    /// "Stay Offline (Templates Only)": persist the choice so the consent sheet
    /// does not return on the next send; builds fall back to the local compiler.
    public func stayOffline() {
        aiOfflineOnly = true
        activeSheet = nil
        toast = "Staying offline — templates & local builds only"
        if let pending = pendingStudioPrompt {
            pendingStudioPrompt = nil
            submitStudioPrompt(pending)
        }
    }

    public func approveEscalation() {
        pendingEscalation = false
        if let w = widgets.first(where: { $0.id == draftWidgetId }) {
            var spec = w.spec
            spec.refreshPolicy.cadence = .autoIOS
            if !spec.dataSourceBindings.contains(where: { $0.sourceType == .remoteMCP }) {
                let endpoint = remoteEndpoints.first(where: { $0.enabled && $0.kind == .remoteMCP }) ?? remoteEndpoints.first(where: { $0.enabled })
                spec.dataSourceBindings.append(WidgetDataBinding(sourceType: .remoteMCP, sourceId: endpoint?.id, readOnly: true))
                if let host = endpoint.flatMap({ URL(string: $0.url)?.host }), !spec.allowedDomains.contains(host) {
                    spec.allowedDomains.append(host)
                }
            }
            updateSpec(spec, widgetId: w.id)
        }
        toast = "Automatic updates enabled"
    }

    // MARK: Navigation helpers

    public func openWidgetInStudio(_ id: String) {
        studioPrompt = "" // drafts must not leak across widgets/threads
        draftWidgetId = id
        activeView = .studio
        path = []
        if widgetChats[id]?.isEmpty != false {
            widgetChats[id] = [ChatMsg(role: "assistant", text: "Loaded \"\(widgets.first(where: { $0.id == id })?.title ?? "Widget")\". Chat below to tweak it, or tap the paintbrush to customize style & content.", widgetId: id)]
        }
        if let idx = widgets.firstIndex(where: { $0.id == id }) {
            widgets[idx].snapshot.updatedAt = Date()
            persistWidget(widgets[idx])
        }
    }

    public func newBlankStudio(prefill: String = "") {
        draftWidgetId = nil
        studioMessages = []
        pendingEscalation = false
        studioPrompt = prefill
        activeView = .studio
        path = []
    }

    public func finishOnboarding(vibePrompt: String?, openTemplates: Bool = false) {
        // Starter credits are granted exactly once in init via
        // CreditLedgerLogic.ensureStarterGrant (persisted flag). Replaying
        // onboarding must not re-grant credits or reset the AI mode — doing
        // so let users farm a free balance back to 50cr at will.
        onboarded = true
        path = []
        if let pendingId = pendingImportId {
            pendingImportId = nil
            activeView = .studio
            newBlankStudio(prefill: "")
            Task { @MainActor in
                await self.importSharedWidget(id: pendingId)
            }
            return
        }
        if openTemplates {
            activeView = .gallery
            return
        }
        activeView = .studio
        newBlankStudio(prefill: vibePrompt ?? "")
    }

    // MARK: - Edit Family Preservation Helpers

    private static let explicitSizeChangeRegex = try! NSRegularExpression(
        pattern: #"\b(small|medium|large|bigger|smaller|compact|wider|taller|expand|resize|2x2|4x2|4x4)\b"#,
        options: .caseInsensitive
    )

    static func promptRequestsFamilyChange(_ prompt: String) -> Bool {
        let range = NSRange(location: 0, length: prompt.utf16.count)
        return explicitSizeChangeRegex.firstMatch(in: prompt, options: [], range: range) != nil
    }

    static func specRequiresMediumOrLarger(_ spec: WidgetSpec) -> Bool {
        func requiresWideOrTall(_ node: WidgetNode, stack: Set<String> = []) -> Bool {
            switch node {
            case .checklist, .bulletList, .quickAddRow, .scoreGrid,
                 .barChart, .sparkline, .heatmap, .stackedBar, .miniCalendar, .weekStrip:
                return true
            case .component(let name):
                guard !stack.contains(name), let body = spec.components[name] else { return false }
                return requiresWideOrTall(body, stack: stack.union([name]))
            case .familyFilter(let fams, let child):
                guard fams.contains(.small) else { return false }
                return requiresWideOrTall(child, stack: stack)
            case .when(_, let show, let otherwise):
                return requiresWideOrTall(show, stack: stack) || (otherwise.map { requiresWideOrTall($0, stack: stack) } ?? false)
            case .vStack(_, _, _, let children), .hStack(_, _, let children), .zStack(_, _, let children), .grid(_, _, let children):
                return children.contains { requiresWideOrTall($0, stack: stack) }
            default:
                return false
            }
        }
        if let layout = spec.layout, layout != .custom, let slots = spec.slots, !slots.isEmpty {
            if layout == .checklistCard || layout == .chartCard { return true }
            return slots.allNodes.contains { requiresWideOrTall($0.node) }
        }
        return requiresWideOrTall(spec.rootNode)
    }

}
