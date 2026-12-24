import Foundation

// Pure credit / budget / timeline policy logic (testable without StoreKit or UI).
public enum CreditsError: Error, Equatable, Sendable {
    case insufficientCredits(required: Int, balance: Int)
    case dailyCapReached(used: Int, cap: Int)
    case byokKeyMissing
    public var message: String {
        switch self {
        case .insufficientCredits(let r, let b): return "Need \(r) credit\(r == 1 ? "" : "s") but only \(b) available."
        case .dailyCapReached(let u, let c): return "Daily AI cap reached (\(u)/\(c))."
        case .byokKeyMissing: return "No BYOK key saved — connect a provider in Settings."
        }
    }
}

public enum CreditCost {
    public static let starterGrant = 9
    public static let newBuild = 3
    public static let edit = 1
    public static let buildOrEdit = 3
    public static let refreshOrAsk = 1
    public static let local = 0
    public static func cost(tier: AITaskTier, mode: AIMode, isEdit: Bool = false) -> Int {
        if mode == .byok { return 0 }
        if tier == .builder { return isEdit ? edit : newBuild }
        return refreshOrAsk
    }
}

public enum CreditLedgerLogic {
    public static func deduct(balance: Int, cost: Int) throws -> Int {
        guard balance >= cost else { throw CreditsError.insufficientCredits(required: cost, balance: balance) }
        return balance - cost
    }
    public static func deduct(balance: Int, tier: AITaskTier, mode: AIMode, isEdit: Bool = false) throws -> Int {
        try deduct(balance: balance, cost: CreditCost.cost(tier: tier, mode: mode, isEdit: isEdit))
    }
    public static func ensureStarterGrant(balance: Int, defaults: UserDefaults) -> (balance: Int, granted: Bool) {
        guard !defaults.bool(forKey: "credits.starter_claimed") else { return (balance, false) }
        defaults.set(true, forKey: "credits.starter_claimed")
        defaults.set(max(balance, 0) + CreditCost.starterGrant, forKey: "credits.balance")
        return (max(balance, 0) + CreditCost.starterGrant, true)
    }
}

public enum TimelineDecision: Equatable, Sendable {
    case pausedAfter7DaysInactive
    case manualTap
    case healthLocked
    case fetchLocal
}

/// Timeline guardrail ordering driven by v2 `spec.sources` & app-level privacy settings.
public enum TimelineGuardrail {
    public static func decide(
        spec: WidgetSpec,
        now: Date,
        lastAppOpenDate: Date,
        pauseAfter7DaysInactive: Bool = false,
        healthLocked: Bool = false
    ) -> TimelineDecision {
        if pauseAfter7DaysInactive, now.timeIntervalSince(lastAppOpenDate) > 7 * 86400 {
            return .pausedAfter7DaysInactive
        }
        guard spec.hasLiveSources else {
            return .manualTap
        }
        if spec.primaryCadence == .manual {
            return .manualTap
        }
        let usesHealth = (spec.sources ?? []).contains { $0.kind == "health" }
        if usesHealth && healthLocked {
            return .healthLocked
        }
        return .fetchLocal
    }
}

public enum DailyCallTracker {
    public static func key(for date: Date = Date()) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        return "dailyAICallCount_" + f.string(from: date)
    }
    public static func used(defaults: UserDefaults = AppGroupStore.defaults, date: Date = Date()) -> Int {
        defaults.integer(forKey: key(for: date))
    }
    public static func record(defaults: UserDefaults = AppGroupStore.defaults, date: Date = Date()) {
        defaults.set(used(defaults: defaults, date: date) + 1, forKey: key(for: date))
    }
    public static func clearAll(defaults: UserDefaults = AppGroupStore.defaults) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("dailyAICallCount_") {
            defaults.removeObject(forKey: key)
        }
    }
    public static func cap(defaults: UserDefaults = AppGroupStore.defaults) -> Int {
        let c = defaults.integer(forKey: "dailyAICallCap")
        return c == 0 ? 20 : min(100, max(5, c))
    }
}
