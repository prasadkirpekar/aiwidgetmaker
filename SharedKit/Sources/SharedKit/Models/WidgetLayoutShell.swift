import Foundation

public enum WidgetLayoutShell: String, Codable, Sendable, CaseIterable {
    case heroMetric
    case splitRing
    case chartCard
    case checklistCard
    case countdownHero
    case stack
}

public struct WidgetLayoutSlots: Codable, Equatable, Sendable {
    public var header: WidgetNode?
    public var primary: WidgetNode
    public var secondary: WidgetNode?
    public var actions: WidgetNode?
    public var footer: WidgetNode?

    public init(
        header: WidgetNode? = nil,
        primary: WidgetNode,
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

    public var allNodes: [(name: String, node: WidgetNode)] {
        var out: [(String, WidgetNode)] = []
        if let header { out.append(("header", header)) }
        out.append(("primary", primary))
        if let secondary { out.append(("secondary", secondary)) }
        if let actions { out.append(("actions", actions)) }
        if let footer { out.append(("footer", footer)) }
        return out
    }
}

public struct WidgetLayout: Codable, Equatable, Sendable {
    public var shell: WidgetLayoutShell
    public var slots: WidgetLayoutSlots

    private enum CodingKeys: String, CodingKey {
        case shell, slots
    }

    private enum StackSlotsKeys: String, CodingKey {
        case primary
    }

    public init(shell: WidgetLayoutShell, slots: WidgetLayoutSlots) {
        self.shell = shell
        self.slots = slots
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        shell = try c.decode(WidgetLayoutShell.self, forKey: .shell)
        slots = try c.decode(WidgetLayoutSlots.self, forKey: .slots)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(shell, forKey: .shell)
        if shell == .stack {
            // StackLayoutSlotsSchema only expects slots.primary
            var sc = c.nestedContainer(keyedBy: StackSlotsKeys.self, forKey: .slots)
            try sc.encode(slots.primary, forKey: .primary)
        } else {
            try c.encode(slots, forKey: .slots)
        }
    }
}
