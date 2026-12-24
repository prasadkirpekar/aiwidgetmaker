import Foundation
import AppIntents
import WidgetKit

// 5-second Tap-Again safeguard for write actions on live sources.
public enum ConfirmWriteGate {
    public enum Outcome: Equatable { case awaitingSecondTap, confirmed }

    public static func pendingKey(widgetId: String, actionId: String) -> String {
        "pendingConfirm_\(widgetId)_\(actionId)"
    }

    public static func evaluate(
        widgetId: String,
        actionId: String,
        now: Date = Date(),
        defaults: UserDefaults = AppGroupStore.defaults
    ) -> Outcome {
        let key = pendingKey(widgetId: widgetId, actionId: actionId)
        let pending = defaults.double(forKey: key)
        if pending > 0, now.timeIntervalSince1970 - pending <= 5.0 {
            defaults.removeObject(forKey: key)
            return .confirmed
        }
        defaults.set(now.timeIntervalSince1970, forKey: key)
        return .awaitingSecondTap
    }

    public static func executeConfirmedMCPWrite(
        widgetId: String,
        sourceId: String,
        writeTool: String,
        argumentsJSON: String = "{}",
        session: URLSession = .shared,
        store: AppGroupStore = .shared
    ) async -> String {
        guard let spec = store.loadSpec(widgetId: widgetId),
              let srcDecl = spec.sources?.first(where: { $0.id == sourceId }) else {
            return "Confirmed · \(writeTool)"
        }
        let sources = store.loadSources()
        let custom = sources.first(where: {
            $0.enabled && ($0.id == srcDecl.kind || WidgetDataRefresher.capabilityId(for: $0.id) == srcDecl.kind)
        }) ?? sources.first(where: { $0.enabled && $0.kind == .remoteMCP })
        guard let custom, custom.enabled else {
            return "Confirmed · \(writeTool)"
        }
        if custom.readOnly && MCPToolDescriptor.isMutatingToolName(writeTool) {
            return "Blocked · Read-only MCP"
        }
        let token = KeychainStore.read(key: "source.secret.\(custom.id)")
        let client = StreamableMCPClient(session: session, timeout: 8)
        do {
            _ = try await client.callTool(
                serverURL: custom.url,
                token: token,
                toolName: writeTool,
                argumentsJSON: argumentsJSON,
                readOnly: false
            )
            return "Done · \(writeTool)"
        } catch {
            return "Failed · \(writeTool)"
        }
    }
}

public struct ConfirmWriteActionIntent: AppIntent {
    public static var title: LocalizedStringResource = "Confirm Action"
    public static var description = IntentDescription("Tap again within 5 seconds to confirm a write action.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "Source ID") public var sourceId: String
    @Parameter(title: "Write Tool") public var writeTool: String
    @Parameter(title: "Arguments JSON") public var argumentsJSON: String

    public init() { widgetId = ""; sourceId = ""; writeTool = ""; argumentsJSON = "{}" }
    public init(widgetId: String, sourceId: String, writeTool: String, argumentsJSON: String = "{}") {
        self.widgetId = widgetId
        self.sourceId = sourceId
        self.writeTool = writeTool
        self.argumentsJSON = argumentsJSON
    }

    public func perform() async throws -> some IntentResult {
        let actionId = "\(sourceId):\(writeTool)"
        let outcome = ConfirmWriteGate.evaluate(widgetId: widgetId, actionId: actionId)
        switch outcome {
        case .awaitingSecondTap:
            _ = AppGroupStore.shared.mutateState(widgetId: widgetId) { st in
                st.lastError = "Tap again to confirm"
            }
        case .confirmed:
            let status = await ConfirmWriteGate.executeConfirmedMCPWrite(
                widgetId: widgetId,
                sourceId: sourceId,
                writeTool: writeTool,
                argumentsJSON: argumentsJSON
            )
            _ = AppGroupStore.shared.mutateState(widgetId: widgetId) { st in
                st.lastError = status
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
