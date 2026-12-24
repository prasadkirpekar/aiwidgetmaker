import Foundation
import os
import UIKit
import SwiftData
import EventKit
import SharedKit

extension AppCoordinator {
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

        if aiOfflineOnly {
            appendStudioMessage(ChatMsg(role: "user", text: text))
            studioPrompt = ""
            appendStudioMessage(ChatMsg(
                role: "assistant",
                text: "You're in offline templates-only mode. Turn on AI in Settings → AI Privacy & Disclosure to build or edit custom widgets, or pick from 140+ ready-made templates.",
                kind: "offline",
                widgetId: draftWidgetId
            ))
            return
        }

        if !aiConsentAccepted {
            pendingStudioPrompt = text
            activeSheet = .consent
            return
        }

        // Design Doc §6: sign-in required for BOTH Hosted and BYOK generation.
        if !isSignedInWithApple {
            pendingStudioPrompt = text
            activeSheet = .appleSignIn(resumePaywall: false)
            return
        }

        if mode == .credits && !remoteConfig.hostedAIEnabled {
            mode = .byok
            appendStudioMessage(ChatMsg(role: "user", text: text))
            studioPrompt = ""
            appendStudioMessage(ChatMsg(
                role: "assistant",
                text: "Hosted Widget AI is temporarily paused. Connect your own API key in Settings → AI Provider, or build widgets for free with ChatGPT, Claude, or Gemini MCP.",
                kind: "offline",
                widgetId: draftWidgetId
            ))
            return
        }

        if mode == .byok && !hasConnectedBYOK() {
            toast = "Add an API key in Settings first"
            path.append(.byokProvider(providerId: "openai"))
            return
        }

        let currentWidget = draftWidgetId.flatMap { wid in widgets.first(where: { $0.id == wid }) }
        let isEditingDraft = currentWidget != nil && currentWidget?.isLegacyFormat1 == false
        let requiredCredits = isEditingDraft ? remoteConfig.editCost : remoteConfig.buildCost
        if mode == .credits && credits < requiredCredits {
            let costNote = isEditingDraft
                ? "editing uses \(remoteConfig.editCost) \(remoteConfig.editCost == 1 ? "credit" : "credits")"
                : "building a new widget uses \(remoteConfig.buildCost) credits (edits use \(remoteConfig.editCost) \(remoteConfig.editCost == 1 ? "credit" : "credits"))"
            appendStudioMessage(ChatMsg(
                role: "assistant",
                text: "You have \(credits) Widget AI \(credits == 1 ? "credit" : "credits") remaining — \(costNote). Buy a credit pack or connect your own API key to continue.",
                kind: "nocredits",
                widgetId: draftWidgetId
            ))
            return
        }

        appendStudioMessage(ChatMsg(role: "user", text: text))
        studioPrompt = ""
        generating = true
        genStep = 0
        if mode == .byok, let p = activeProviderWithKey() {
            let modelLabel = p.builderModel.isEmpty ? p.providerId.displayName : p.builderModel
            generatingDetail = "Preparing \(modelLabel)…"
        } else {
            generatingDetail = "Designing with Widget AI…"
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

    @MainActor
    public func refreshWidgetLiveData(_ widgetId: String) async {
        guard let idx = widgets.firstIndex(where: { $0.id == widgetId }) else { return }
        let w = widgets[idx]
        guard !w.isLegacyFormat1 else { return }
        let sourcesSnapshot = remoteEndpoints.map { $0.toSharedConfig() }
        let refreshed = await WidgetDataRefresher().refresh(spec: w.spec, state: w.state, isWidgetExtension: false, sources: sourcesSnapshot)
        if refreshed.state != w.state {
            applyState(refreshed.state, toWidgetId: w.id)
        } else if WidgetDataRefresher.hasMediaNodes(in: w.spec) {
            reloadWidgets()
        }
    }

    @MainActor
    public func refreshAllBoundWidgets() async {
        let targets = widgets.filter { w in
            !w.isLegacyFormat1 && (w.spec.hasLiveSources || WidgetDataRefresher.hasMediaNodes(in: w.spec))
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
        let isEditingV2 = existing != nil && existing?.isLegacyFormat1 == false
        do {
            let capabilities = CapabilityReporter.current(
                nativeSources: nativeSources,
                remoteEndpoints: remoteEndpoints,
                excludedSourceIds: studioExcludedSourceIds
            )
            let onPhase: @Sendable (Int, String?) -> Void = { step, detail in
                Task { @MainActor [weak self] in
                    self?.genStep = step
                    if let detail { self?.generatingDetail = detail }
                }
            }

            let engine: WidgetGenerationEngine
            if mode == .byok, let prov = activeProviderWithKey() {
                engine = .byok(
                    provider: prov.providerId,
                    model: prov.builderModel.isEmpty ? AIProviderConfig.seedDefaultModel(for: prov.providerId) : prov.builderModel,
                    customEndpoint: prov.providerId == .custom ? prov.endpoint : nil
                )
            } else {
                engine = .hosted
            }

            let result = try await WidgetGenerationClient().generate(
                mode: isEditingV2 ? "edit" : "build",
                prompt: prompt,
                baseSpec: isEditingV2 ? existing?.spec : nil,
                engine: engine,
                capabilities: capabilities,
                onPhase: onPhase
            )

            genStep = 2
            generatingDetail = "Finishing your preview…"
            await Task.yield()

            if case .byok = engine {
                dailyCallsUsed += 1
                DailyCallTracker.record()
                addLedger(
                    type: "byok",
                    title: isEditingV2 ? "Edited \"\(existing!.title)\" (Own Key)" : "Built widget (Own Key)",
                    meta: "Just now · \(result.model)",
                    delta: 0
                )
            } else {
                if let bal = result.remainingBalance {
                    credits = bal
                } else {
                    credits = AppGroupStore.defaults.integer(forKey: "credits.balance")
                }
                dailyCallsUsed += 1
                DailyCallTracker.record()
                addLedger(
                    type: "build",
                    title: isEditingV2 ? "Edited \"\(existing!.title)\"" : "Built widget",
                    meta: "Just now · Widget AI",
                    delta: -result.creditsDeducted
                )
            }

            var spec = result.spec
            var nextState = result.state
            let targetWidgetId: String

            if let existing, let idx = widgets.firstIndex(where: { $0.id == existing.id }) {
                if !existing.isLegacyFormat1 {
                    var history = specHistory[existing.id] ?? []
                    history.append(existing.spec)
                    if history.count > 5 { history.removeFirst(history.count - 5) }
                    specHistory[existing.id] = history
                }
                spec.id = existing.id
                nextState.widgetId = existing.id
                let updated = StudioWidget(
                    spec: spec,
                    state: nextState.reconciled(with: spec),
                    lastNotice: result.notice,
                    legacyPayload: nil,
                    detectedOnHomeScreen: existing.detectedOnHomeScreen
                )
                widgets[idx] = updated
                targetWidgetId = existing.id
                persistWidget(updated)
                appendStudioMessage(ChatMsg(
                    role: "assistant",
                    text: "Updated \"\(spec.title)\". Keep chatting to tweak it, or tap the paintbrush icon to customize style & content.",
                    widgetId: existing.id
                ))
            } else {
                if spec.id.isEmpty || widgets.contains(where: { $0.id == spec.id }) {
                    spec.id = "w-" + UUID().uuidString.prefix(8).lowercased()
                }
                nextState.widgetId = spec.id
                let w = StudioWidget(
                    spec: spec,
                    state: nextState.reconciled(with: spec),
                    lastNotice: result.notice,
                    legacyPayload: nil,
                    detectedOnHomeScreen: false
                )
                widgets.insert(w, at: 0)
                draftWidgetId = spec.id
                targetWidgetId = spec.id
                var msgs = studioMessages
                msgs.append(ChatMsg(
                    role: "assistant",
                    text: "Built \"\(spec.title)\". Tap the paintbrush icon at the top to customize colors, fonts & content, or ask me to adjust it below.",
                    widgetId: spec.id
                ))
                widgetChats[spec.id] = msgs
                studioMessages = []
                persistWidget(w)
                persistChats(widgetId: spec.id)
            }

            if let notice = result.notice, !notice.isEmpty {
                appendStudioMessage(ChatMsg(role: "assistant", text: notice, kind: "notice", widgetId: targetWidgetId))
            }

            // Prompt OS permissions when the generated spec references notDetermined EventKit sources
            if let srcs = spec.sources {
                if srcs.contains(where: { $0.kind == "calendar" }) && EventKitSnapshotReader.calendarStatus == "notDetermined" {
                    _ = try? await EKEventStore().requestFullAccessToEvents()
                }
                if srcs.contains(where: { $0.kind == "reminders" }) && EventKitSnapshotReader.remindersStatus == "notDetermined" {
                    _ = try? await EKEventStore().requestFullAccessToReminders()
                }
            }

            if spec.hasLiveSources || WidgetDataRefresher.hasMediaNodes(in: spec) {
                generatingDetail = "Loading live data…"
                await refreshWidgetLiveData(targetWidgetId)
            }
            reloadWidgets()
            toast = "Your widget is ready!"
        } catch AIServiceError.signInRequired {
            isSignedInWithApple = false
            credits = 0
            pendingStudioPrompt = prompt
            activeSheet = .appleSignIn(resumePaywall: false)
        } catch {
            appendStudioMessage(ChatMsg(
                role: "assistant",
                text: "Couldn't build that widget — \(FriendlyError.message(for: error)) Your existing widget wasn't changed.",
                widgetId: editingId
            ))
        }
    }

    @MainActor
    public func rebuildLegacyWidget(_ widgetId: String) async {
        guard let idx = widgets.firstIndex(where: { $0.id == widgetId }),
              let legacy = widgets[idx].legacyPayload else { return }

        if !isSignedInWithApple {
            pendingLegacyRebuildId = widgetId
            activeSheet = .appleSignIn(resumePaywall: false)
            return
        }

        generating = true
        generatingDetail = "Upgrading widget…"
        defer {
            generating = false
            generatingDetail = ""
        }

        do {
            let converted = try await WidgetGenerationClient().convertLegacyV1(
                rawSpecJSON: legacy.rawSpecJSON,
                rawSnapshotJSON: legacy.rawSnapshotJSON
            )
            var spec = converted.spec
            spec.id = widgetId
            var st = converted.state.reconciled(with: spec)
            st.widgetId = widgetId
            let upgraded = StudioWidget(
                spec: spec,
                state: st,
                lastNotice: converted.notice,
                legacyPayload: nil,
                detectedOnHomeScreen: widgets[idx].detectedOnHomeScreen
            )
            widgets[idx] = upgraded
            persistWidget(upgraded, reload: true)
            toast = "Upgraded \"\(spec.title)\" for free!"
            appendStudioMessage(ChatMsg(
                role: "assistant",
                text: "Upgraded \"\(spec.title)\" to the new Widget Engine v2 at no cost.",
                widgetId: widgetId
            ))
        } catch AIServiceError.signInRequired {
            isSignedInWithApple = false
            credits = 0
            pendingLegacyRebuildId = widgetId
            activeSheet = .appleSignIn(resumePaywall: false)
        } catch {
            openWidgetInStudio(widgetId)
            appendStudioMessage(ChatMsg(
                role: "assistant",
                text: "Automatic upgrade couldn't convert \"\(legacy.title)\". Describe what you'd like below to rebuild it with AI.",
                kind: "notice",
                widgetId: widgetId
            ))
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

    public func stayOffline() {
        aiOfflineOnly = true
        activeSheet = nil
        toast = "Staying offline — templates only"
    }

    public func approveEscalation() {
        pendingEscalation = false
        toast = "Updated"
    }

    public func openWidgetInStudio(_ id: String) {
        studioPrompt = ""
        draftWidgetId = id
        activeView = .studio
        path = []
        if widgetChats[id]?.isEmpty != false {
            let w = widgets.first(where: { $0.id == id })
            let msg = w?.isLegacyFormat1 == true
                ? "\"\(w?.title ?? "Widget")\" was made with an older version. Tap Upgrade to convert it for free, or describe changes below to rebuild it."
                : "Loaded \"\(w?.title ?? "Widget")\". Chat below to tweak it, or tap the paintbrush to customize style & content."
            widgetChats[id] = [ChatMsg(role: "assistant", text: msg, widgetId: id)]
        }
        if let idx = widgets.firstIndex(where: { $0.id == id }), !widgets[idx].isLegacyFormat1 {
            widgets[idx].state.updatedAt = Date()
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
}
