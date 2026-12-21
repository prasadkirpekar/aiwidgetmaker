import Foundation
import AppIntents
import WidgetKit

// LLD §7.3.4 — 5-second Tap-Again safeguard for MCP write actions.
public enum ConfirmWriteGate {
    public enum Outcome: Equatable { case awaitingSecondTap, confirmed }

    public static func pendingKey(widgetId: String, actionId: String) -> String {
        "pendingConfirm_\(widgetId)_\(actionId)"
    }

    /// First tap (or tap after >5s) arms the confirm and returns .awaitingSecondTap;
    /// a second tap within 5.0s returns .confirmed and clears the timestamp.
    public static func evaluate(widgetId: String, actionId: String, now: Date = Date(),
                                defaults: UserDefaults = AppGroupStore.defaults) -> Outcome {
        let key = pendingKey(widgetId: widgetId, actionId: actionId)
        let pending = defaults.double(forKey: key)
        if pending > 0, now.timeIntervalSince1970 - pending <= 5.0 {
            defaults.removeObject(forKey: key)
            return .confirmed
        }
        defaults.set(now.timeIntervalSince1970, forKey: key)
        return .awaitingSecondTap
    }

    /// Executes the confirmed MCP tool if a Remote MCP source is bound to `widgetId`,
    /// enforcing the read-only guard on mutating tool names.
    public static func executeConfirmedMCPWrite(
        widgetId: String,
        mcpToolName: String,
        session: URLSession = .shared,
        store: AppGroupStore = .shared
    ) async -> String {
        guard let spec = store.loadSpec(widgetId: widgetId),
              let binding = spec.dataSourceBindings.first(where: { $0.sourceType == .remoteMCP }) else {
            return "Confirmed · \(mcpToolName)"
        }
        let sources = store.loadSources()
        let source = binding.sourceId.flatMap { sid in sources.first(where: { $0.id == sid }) }
            ?? sources.first(where: { $0.enabled && $0.kind == .remoteMCP })
        guard let source, source.enabled else {
            return "Confirmed · \(mcpToolName)"
        }
        if (binding.readOnly || source.readOnly), WidgetSpecValidator.isMutatingToolName(mcpToolName) {
            return "Blocked · Read-only MCP"
        }
        let token = KeychainStore.read(key: "source.secret.\(source.id)")
        let client = StreamableMCPClient(session: session, timeout: 8)
        do {
            _ = try await client.callTool(
                serverURL: source.url,
                token: token,
                toolName: mcpToolName,
                argumentsJSON: binding.mcpArgumentsJSON ?? "{}",
                readOnly: false
            )
            return "Done · \(mcpToolName)"
        } catch {
            return "Failed · \(mcpToolName)"
        }
    }
}

public struct ConfirmWriteActionIntent: AppIntent {
    public static var title: LocalizedStringResource = "Confirm Action"
    public static var description = IntentDescription("Tap again within 5 seconds to confirm a write action.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "Action ID") public var actionId: String
    @Parameter(title: "MCP Tool") public var mcpToolName: String

    public init() { widgetId = ""; actionId = ""; mcpToolName = "" }
    public init(widgetId: String, actionId: String, mcpToolName: String) {
        self.widgetId = widgetId; self.actionId = actionId; self.mcpToolName = mcpToolName
    }

    public func perform() async throws -> some IntentResult {
        let outcome = ConfirmWriteGate.evaluate(widgetId: widgetId, actionId: actionId)
        switch outcome {
        case .awaitingSecondTap:
            _ = AppGroupStore.shared.mutateSnapshot(widgetId: widgetId) { snap in
                snap.lastError = "Tap again to confirm"
            }
        case .confirmed:
            let footerStatus = await ConfirmWriteGate.executeConfirmedMCPWrite(widgetId: widgetId, mcpToolName: mcpToolName)
            _ = AppGroupStore.shared.mutateSnapshot(widgetId: widgetId) { snap in
                snap.lastError = nil
                snap.strings["footerMeta"] = footerStatus
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
