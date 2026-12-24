import Foundation
import SharedKit

public enum AppTab: String, Sendable { case studio, widgets, gallery, settings }

public enum Route: Hashable, Sendable {
    case inspector(widgetId: String)
    case dataSources
    case aiProvider
    case byokProvider(providerId: String)
    case ledger
}

public enum SheetKind: Equatable, Sendable {
    case paywall
    case addToHome(widgetId: String)
    case consent
    case widgetAccess(sourceName: String)
    case addSource(kind: RemoteSourceKind)
    case widgetSettings(widgetId: String)
    case widgetCustomizer(widgetId: String)
    case appleSignIn(resumePaywall: Bool)
}

public struct StudioWidget: Identifiable, Equatable, Sendable {
    public var id: String
    public var spec: WidgetSpec
    public var state: WidgetState
    public var lastNotice: String? = nil
    public var legacyPayload: LegacyV1WidgetPayload? = nil
    public var detectedOnHomeScreen: Bool = false

    public init(
        spec: WidgetSpec,
        state: WidgetState,
        lastNotice: String? = nil,
        legacyPayload: LegacyV1WidgetPayload? = nil,
        detectedOnHomeScreen: Bool = false
    ) {
        self.id = spec.id
        self.spec = spec
        self.state = state
        self.lastNotice = lastNotice
        self.legacyPayload = legacyPayload
        self.detectedOnHomeScreen = detectedOnHomeScreen
    }

    public static func legacyPlaceholder(payload: LegacyV1WidgetPayload) -> StudioWidget {
        let placeholderSpec = WidgetSpec(
            id: payload.id,
            title: payload.title,
            family: .medium,
            style: WidgetStyle(theme: .adaptive),
            state: [],
            layout: WidgetLayout(shell: .stack, slots: WidgetLayoutSlots(primary: .text(payload.title, style: .headline)))
        )
        return StudioWidget(
            spec: placeholderSpec,
            state: WidgetState(widgetId: payload.id),
            legacyPayload: payload,
            detectedOnHomeScreen: false
        )
    }

    public var isLegacyFormat1: Bool { legacyPayload != nil }
    public var title: String { legacyPayload?.title ?? spec.title }
    public var theme: WidgetSurfaceTheme { spec.style.theme }
    public var isAI: Bool { false }
    public var sourcesLabel: String {
        let srcs = spec.sources ?? []
        if srcs.isEmpty { return "Local Storage" }
        let labels = srcs.map { src -> String in
            switch src.kind {
            case "calendar": return "Apple Calendar"
            case "reminders": return "Apple Reminders"
            case "health": return "Apple Health"
            case "weather": return "Weather"
            default: return src.kind
            }
        }
        return labels.joined(separator: " · ")
    }
    public var externalDomainLabel: String { "None (On-device)" }
}

public struct ChatMsg: Identifiable, Equatable, Sendable {
    public var id = UUID().uuidString
    public var role: String // user | assistant
    public var kind: String = "standard" // standard | nocredits | notice | offline
    public var text: String
    public var widgetId: String?
    public init(role: String, text: String, kind: String = "standard", widgetId: String? = nil) {
        self.role = role; self.text = text; self.kind = kind; self.widgetId = widgetId
    }
}

public struct LedgerEntry: Identifiable, Equatable, Sendable {
    public var id: String
    public var type: String
    public var title: String
    public var meta: String
    public var delta: Int
    public var date: Date
}

public struct NativeSource: Identifiable, Equatable, Sendable {
    public var id: String; public var name: String; public var tech: String; public var enabled: Bool
}

public struct RemoteEndpoint: Identifiable, Equatable, Sendable {
    public var id: String; public var name: String; public var url: String; public var authHeader: String
    public var tokenMask: String; public var readOnly: Bool; public var enabled: Bool
    public var tools: [String]; public var testStatus: String?
    public var kind: RemoteSourceKind = .remoteMCP
    public var httpMethod: String = "GET"
    public var queryParams: [RESTQueryParam] = []
    public var requestBody: String? = nil
    public var toolDescriptors: [MCPToolDescriptor] = []
    public var sampleResponse: String? = nil
    public var sampleSchema: [String] = []
    public var sampleCapturedAt: Date? = nil
    public var fields: [CustomSourceFieldMapping] = []
    public var writes: [SourceManifestWrite] = []

    public func toSharedConfig() -> SharedDataSourceConfig {
        let sanitizedParams = queryParams.map { p in
            p.isSecret ? RESTQueryParam(id: p.id, name: p.name, value: "", isSecret: true) : p
        }
        return SharedDataSourceConfig(
            id: id,
            kind: kind,
            name: name,
            url: url,
            authHeader: authHeader,
            httpMethod: httpMethod,
            queryParams: sanitizedParams,
            requestBody: requestBody,
            readOnly: readOnly,
            enabled: enabled,
            tools: toolDescriptors.isEmpty ? tools.map { MCPToolDescriptor(name: $0) } : toolDescriptors,
            sampleResponse: sampleResponse,
            sampleSchema: sampleSchema,
            sampleCapturedAt: sampleCapturedAt,
            fields: fields,
            writes: writes
        )
    }
}

public struct AddSourceFormData: Equatable, Sendable {
    public var editingId: String? = nil
    public var kind: RemoteSourceKind = .restAPI
    public var label: String = "My REST API"
    public var url: String = "https://api.example.com/v1/status"
    public var authHeader: String = "Authorization: Bearer"
    public var httpMethod: String = "GET"
    public var queryParams: [RESTQueryParam] = []
    public var requestBody: String = ""
    public var token: String = ""
    public var readOnly: Bool = true
    public var testResult: String?
    public var toolDescriptors: [MCPToolDescriptor] = []
    public var sampleResponse: String? = nil
    public var sampleSchema: [String] = []
    public var sampleCapturedAt: Date? = nil
    public var fields: [CustomSourceFieldMapping] = []
    public var writes: [SourceManifestWrite] = []

    public static func defaults(for kind: RemoteSourceKind) -> AddSourceFormData {
        switch kind {
        case .restAPI:
            return AddSourceFormData(kind: .restAPI, label: "My REST API", url: "https://api.example.com/v1/status", authHeader: "Authorization: Bearer", httpMethod: "GET", queryParams: [], requestBody: "", token: "", readOnly: true, testResult: nil)
        case .rss:
            return AddSourceFormData(kind: .rss, label: "My RSS Feed", url: "https://example.com/feed.xml", authHeader: "", httpMethod: "GET", queryParams: [], requestBody: "", token: "", readOnly: true, testResult: nil)
        case .remoteMCP:
            return AddSourceFormData(kind: .remoteMCP, label: "My MCP Server", url: "https://mcp.example.com/mcp", authHeader: "Authorization: Bearer", httpMethod: "GET", queryParams: [], requestBody: "", token: "", readOnly: true, testResult: nil)
        case .shortcut:
            return AddSourceFormData(kind: .shortcut, label: "My Shortcut", url: "", authHeader: "", httpMethod: "GET", queryParams: [], requestBody: "", token: "", readOnly: true, testResult: nil)
        }
    }
}
