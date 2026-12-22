import Foundation

/// Designer-tuned WidgetKit layout shells that guarantee balanced spacing, hierarchy,
/// and responsive Small / Medium / Large reflow. Use `.custom` (or omit `layout`) to
/// render `rootNode` directly for bespoke widget structures.
public enum WidgetLayoutShell: String, Codable, Sendable, CaseIterable {
    case heroMetric
    case splitRing
    case chartCard
    case checklistCard
    case countdownHero
    case custom
}

/// Named content slots placed into a `WidgetLayoutShell` by SwiftUI (and the web preview).
public struct WidgetLayoutSlots: Codable, Equatable, Sendable {
    public var header: WidgetNode?
    public var primary: WidgetNode?
    public var secondary: WidgetNode?
    public var actions: WidgetNode?
    public var footer: WidgetNode?

    public init(
        header: WidgetNode? = nil,
        primary: WidgetNode? = nil,
        secondary: WidgetNode? = nil,
        actions: WidgetNode? = nil,
        footer: WidgetNode? = nil
    ) {
        self.header = header
        self.primary = primary
        self.secondary = secondary
        self.actions = actions
        self.footer = footer
    }

    public var isEmpty: Bool {
        header == nil && primary == nil && secondary == nil && actions == nil && footer == nil
    }

    public var allNodes: [(name: String, node: WidgetNode)] {
        var out: [(String, WidgetNode)] = []
        if let header { out.append(("header", header)) }
        if let primary { out.append(("primary", primary)) }
        if let secondary { out.append(("secondary", secondary)) }
        if let actions { out.append(("actions", actions)) }
        if let footer { out.append(("footer", footer)) }
        return out
    }
}
