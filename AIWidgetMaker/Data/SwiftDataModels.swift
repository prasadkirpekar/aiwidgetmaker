import Foundation
import SwiftData

// LLD §5.2 — SwiftData @Model definitions (main app only; WidgetKit never opens this DB).
@Model
public final class WidgetRecord {
    @Attribute(.unique) public var id: String
    public var title: String
    public var specJSON: Data
    public var showInWidgetPicker: Bool
    public var lastOpenedAt: Date
    public var createdAt: Date
    public var updatedAt: Date
    @Relationship(deleteRule: .cascade, inverse: \ChatMessageRecord.widget) public var chatMessages: [ChatMessageRecord] = []

    public init(id: String, title: String, specJSON: Data, showInWidgetPicker: Bool = true) {
        self.id = id; self.title = title; self.specJSON = specJSON; self.showInWidgetPicker = showInWidgetPicker
        self.lastOpenedAt = Date(); self.createdAt = Date(); self.updatedAt = Date()
    }
}

@Model
public final class ChatMessageRecord {
    @Attribute(.unique) public var id: String
    public var role: String
    public var messageKind: String
    public var text: String
    public var embeddedWidgetId: String?
    public var createdAt: Date
    public var widget: WidgetRecord?

    public init(id: String, role: String, messageKind: String = "standard", text: String, embeddedWidgetId: String? = nil, widget: WidgetRecord? = nil) {
        self.id = id; self.role = role; self.messageKind = messageKind; self.text = text
        self.embeddedWidgetId = embeddedWidgetId; self.createdAt = Date(); self.widget = widget
    }
}

@Model
public final class CreditLedgerRecord {
    @Attribute(.unique) public var id: String
    public var eventType: String
    public var title: String
    public var subtitle: String
    public var deltaCredits: Int
    public var createdAt: Date

    public init(id: String = UUID().uuidString, eventType: String, title: String, subtitle: String, deltaCredits: Int, createdAt: Date = Date()) {
        self.id = id; self.eventType = eventType; self.title = title; self.subtitle = subtitle
        self.deltaCredits = deltaCredits; self.createdAt = createdAt
    }
}

@Model
public final class DataSourceRecord {
    @Attribute(.unique) public var id: String
    public var kind: String
    public var label: String
    public var endpointURL: String?
    public var authHeader: String?
    public var keychainKeyRef: String?
    public var readOnly: Bool
    public var isEnabled: Bool
    public var lastTestSummary: String?

    public init(id: String, kind: String, label: String, endpointURL: String? = nil, authHeader: String? = nil,
                keychainKeyRef: String? = nil, readOnly: Bool = true, isEnabled: Bool = true, lastTestSummary: String? = nil) {
        self.id = id; self.kind = kind; self.label = label; self.endpointURL = endpointURL; self.authHeader = authHeader
        self.keychainKeyRef = keychainKeyRef; self.readOnly = readOnly; self.isEnabled = isEnabled; self.lastTestSummary = lastTestSummary
    }
}

@Model
public final class RemoteMCPRecord {
    @Attribute(.unique) public var id: String
    public var label: String
    public var serverURL: String
    public var authHeader: String
    public var keychainKeyRef: String
    public var readOnly: Bool
    public var isEnabled: Bool
    public var discoveredToolsJSON: Data
    public var lastTestSummary: String?

    public init(id: String, label: String, serverURL: String, authHeader: String = "Authorization: Bearer",
                keychainKeyRef: String, readOnly: Bool = true, isEnabled: Bool = true,
                discoveredToolsJSON: Data = Data(), lastTestSummary: String? = nil) {
        self.id = id; self.label = label; self.serverURL = serverURL; self.authHeader = authHeader
        self.keychainKeyRef = keychainKeyRef; self.readOnly = readOnly; self.isEnabled = isEnabled
        self.discoveredToolsJSON = discoveredToolsJSON; self.lastTestSummary = lastTestSummary
    }
}
