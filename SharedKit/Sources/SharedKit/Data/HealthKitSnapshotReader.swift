import Foundation
#if ENABLE_HEALTHKIT
import HealthKit

// Shared read-only HealthKit helper available to both the main app and WidgetKit extension.
// Throws `.databaseInaccessible` when iPhone is locked so callers can serve cached snapshots.
public struct HealthKitSnapshotReader: Sendable {
    public static let readTypes: Set<HKObjectType> = [
        HKQuantityType(.stepCount),
        HKQuantityType(.activeEnergyBurned),
    ]

    public init() {}

    public static var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public static func hasRequestedReadAccess() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        let status = try? await HKHealthStore().statusForAuthorizationRequest(toShare: [], read: readTypes)
        return status == .unnecessary
    }

    public static func unit(for identifier: HKQuantityTypeIdentifier) -> HKUnit {
        switch identifier {
        case .activeEnergyBurned: return .kilocalorie()
        default: return .count()
        }
    }

    public static func extractValue(from quantity: HKQuantity?, unit: HKUnit) -> Double {
        guard let quantity, quantity.is(compatibleWith: unit) else { return 0 }
        return quantity.doubleValue(for: unit)
    }

    public enum HealthError: Error, Equatable {
        case databaseInaccessible
        case notAuthorised
        case unavailable
    }

    /// Requests read authorization only (no data fetch). Returns true when the
    /// request completes without throwing (user responded on device) so callers
    /// can enable the source even if today's query returns no data yet.
    public func requestReadAuthorization() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        do { try await HKHealthStore().requestAuthorization(toShare: [], read: Self.readTypes) } catch { return false }
        let status = try? await HKHealthStore().statusForAuthorizationRequest(toShare: [], read: Self.readTypes)
        return status == .unnecessary
    }

    public func fetchTodayMetrics(requestIfNeeded: Bool = true) async throws -> (steps: Int, activeKcal: Double) {
        let store = HKHealthStore()
        guard HKHealthStore.isHealthDataAvailable() else { throw HealthError.unavailable }
        if requestIfNeeded {
            do { try await store.requestAuthorization(toShare: [], read: Self.readTypes) }
            catch { throw HealthError.notAuthorised }
        } else {
            let status = try? await store.statusForAuthorizationRequest(toShare: [], read: Self.readTypes)
            guard status == .unnecessary else { throw HealthError.notAuthorised }
        }
        do {
            async let steps = querySum(store: store, type: .stepCount, unit: Self.unit(for: .stepCount))
            async let kcal = querySum(store: store, type: .activeEnergyBurned, unit: Self.unit(for: .activeEnergyBurned))
            return (Int(try await steps), try await kcal)
        } catch {
            if (error as NSError).code == HKError.errorDatabaseInaccessible.rawValue {
                throw HealthError.databaseInaccessible
            }
            throw error
        }
    }

    private func querySum(store: HKHealthStore, type: HKQuantityTypeIdentifier, unit: HKUnit) async throws -> Double {
        let qtyType = HKQuantityType(type)
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return try await withCheckedThrowingContinuation { cont in
            let q = HKStatisticsQuery(quantityType: qtyType, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, error in
                if let error {
                    if (error as NSError).code == HKError.errorNoData.rawValue {
                        cont.resume(returning: 0)
                        return
                    }
                    cont.resume(throwing: error)
                    return
                }
                cont.resume(returning: Self.extractValue(from: stats?.sumQuantity(), unit: unit))
            }
            store.execute(q)
        }
    }

    public func snapshot(cached: WidgetSnapshot) async -> WidgetSnapshot {
        do {
            let m = try await fetchTodayMetrics(requestIfNeeded: true)
            var s = cached
            s.widgetId = cached.widgetId
            s.updatedAt = Date()
            apply(metrics: m, to: &s)
            return s
        } catch {
            return cached
        }
    }

    public func snapshot(cached: WidgetSnapshot, metrics: (steps: Int, activeKcal: Double)) -> WidgetSnapshot {
        var s = cached
        s.widgetId = cached.widgetId
        s.updatedAt = Date()
        apply(metrics: metrics, to: &s)
        return s
    }

    @discardableResult
    public func refresh(into snapshot: inout WidgetSnapshot, requestIfNeeded: Bool) async throws -> Bool {
        let metrics = try await fetchTodayMetrics(requestIfNeeded: requestIfNeeded)
        apply(metrics: metrics, to: &snapshot)
        return true
    }

    private func apply(metrics: (steps: Int, activeKcal: Double), to snapshot: inout WidgetSnapshot) {
        let goal = Int(snapshot.numbers["stepGoal"] ?? snapshot.numbers["goal"] ?? 10_000)
        let safeGoal = max(1, goal)
        let pct = min(100, metrics.steps * 100 / safeGoal)
        snapshot.numbers["steps"] = Double(metrics.steps)
        snapshot.numbers["activeKcal"] = metrics.activeKcal.rounded()
        snapshot.numbers["stepGoal"] = Double(safeGoal)
        if snapshot.numbers["goal"] == nil { snapshot.numbers["goal"] = Double(safeGoal) }
        snapshot.numbers["stepGoalPct"] = Double(pct)
        snapshot.strings["stepsLabel"] = "\(metrics.steps.formatted()) steps"
        snapshot.strings["kcalLabel"] = "\(Int(metrics.activeKcal.rounded())) kcal"
        snapshot.strings["kicker"] = "Today's activity"
        snapshot.strings["headline"] = "\(metrics.steps.formatted()) steps · \(Int(metrics.activeKcal.rounded())) kcal"
        snapshot.stringArrays["bullets"] = ["\(pct)% of \(safeGoal.formatted()) step goal", "Active energy: \(Int(metrics.activeKcal.rounded())) kcal"]
    }
}
#else
// Deferred to v1.2 — zero HealthKit symbols linked in v1.0 binary.
public struct HealthKitSnapshotReader: Sendable {
    public init() {}

    public static var isAvailable: Bool { false }
    public static func hasRequestedReadAccess() async -> Bool { false }

    public enum HealthError: Error, Equatable {
        case databaseInaccessible
        case notAuthorised
        case unavailable
    }

    public func requestReadAuthorization() async -> Bool { false }

    public func fetchTodayMetrics(requestIfNeeded: Bool = true) async throws -> (steps: Int, activeKcal: Double) {
        throw HealthError.unavailable
    }

    public func snapshot(cached: WidgetSnapshot) async -> WidgetSnapshot { cached }

    public func snapshot(cached: WidgetSnapshot, metrics: (steps: Int, activeKcal: Double)) -> WidgetSnapshot {
        var s = cached
        s.widgetId = cached.widgetId
        s.updatedAt = Date()
        return s
    }

    @discardableResult
    public func refresh(into snapshot: inout WidgetSnapshot, requestIfNeeded: Bool) async throws -> Bool {
        throw HealthError.unavailable
    }
}
#endif
