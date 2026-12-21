import Foundation
import SharedKit

// MARK: - DTOs (mirror htmlUI state; SwiftData records are the durable layer)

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
    public var snapshot: WidgetSnapshot
    public var detectedOnHomeScreen: Bool = false
    public init(spec: WidgetSpec, snapshot: WidgetSnapshot, detectedOnHomeScreen: Bool = false) {
        self.id = spec.id; self.spec = spec; self.snapshot = snapshot
        self.detectedOnHomeScreen = detectedOnHomeScreen
    }
    public var title: String { spec.title }
    public var kind: WidgetKind { spec.kind }
    public var theme: WidgetSurfaceTheme { spec.surfaceTheme }
    public var isAI: Bool { spec.refreshPolicy.mode == .aiSummary }
    public var sourcesLabel: String {
        let labels = spec.dataSourceBindings.map { b -> String in
            switch b.sourceType {
            case .local: return "Local Storage"
            case .eventKit: return "Apple Calendar"
            case .healthKit: return "Apple Health"
            case .openMeteo: return "Weather"
            case .restToken: return "API Token"
            case .remoteMCP: return "Remote MCP"
            }
        }
        return labels.isEmpty ? "Local Storage" : labels.joined(separator: " · ")
    }
    public var externalDomainLabel: String { spec.allowedDomains.first ?? "None (On-device)" }
}

public struct ChatMsg: Identifiable, Equatable, Sendable {
    public var id = UUID().uuidString
    public var role: String // user | assistant
    public var kind: String = "standard" // standard | nocredits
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
    public var toolDescriptors: [MCPToolDescriptor] = []
    public var sampleResponse: String? = nil
    public var sampleSchema: [String] = []
    public var sampleCapturedAt: Date? = nil
}

public struct AddSourceFormData: Equatable, Sendable {
    public var editingId: String? = nil
    public var kind: RemoteSourceKind = .restAPI
    public var label: String = "My REST API"
    public var url: String = "https://api.example.com/v1/status"
    public var authHeader: String = "Authorization: Bearer"
    public var token: String = ""
    public var readOnly: Bool = true
    public var testResult: String?
    public var toolDescriptors: [MCPToolDescriptor] = []
    public var sampleResponse: String? = nil
    public var sampleSchema: [String] = []
    public var sampleCapturedAt: Date? = nil

    public static func defaults(for kind: RemoteSourceKind) -> AddSourceFormData {
        switch kind {
        case .restAPI:
            return AddSourceFormData(kind: .restAPI, label: "My REST API", url: "https://api.example.com/v1/status", authHeader: "Authorization: Bearer", token: "", readOnly: true, testResult: nil)
        case .rss:
            return AddSourceFormData(kind: .rss, label: "My RSS Feed", url: "https://example.com/feed.xml", authHeader: "", token: "", readOnly: true, testResult: nil)
        case .remoteMCP:
            return AddSourceFormData(kind: .remoteMCP, label: "My MCP Server", url: "https://mcp.example.com/mcp", authHeader: "Authorization: Bearer", token: "", readOnly: true, testResult: nil)
        }
    }
}
