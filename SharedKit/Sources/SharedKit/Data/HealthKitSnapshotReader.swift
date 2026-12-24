import Foundation
#if ENABLE_HEALTHKIT
import HealthKit

// Shared read-only HealthKit helper returning manifest-aligned v2 field maps.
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

    public func readFields(requestIfNeeded: Bool, stepGoal: Int = 10_000) async throws -> [String: StateValue] {
        let m = try await fetchTodayMetrics(requestIfNeeded: requestIfNeeded)
        let safeGoal = max(1, stepGoal)
        let pct = min(100, m.steps * 100 / safeGoal)
        return [
            "steps": .number(Double(m.steps)),
            "activeKcal": .number(m.activeKcal.rounded()),
            "stepGoal": .number(Double(safeGoal)),
            "stepGoalPct": .number(Double(pct)),
            "stepsLabel": .text("\(m.steps.formatted()) steps"),
            "kcalLabel": .text("\(Int(m.activeKcal.rounded())) kcal"),
            "kicker": .text("Today's activity"),
            "headline": .text("\(m.steps.formatted()) steps · \(Int(m.activeKcal.rounded())) kcal"),
            "bullets": .list([
                "\(pct)% of \(safeGoal.formatted()) step goal",
                "Active energy: \(Int(m.activeKcal.rounded())) kcal",
            ]),
        ]
    }
}
#else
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

    public func readFields(requestIfNeeded: Bool, stepGoal: Int = 10_000) async throws -> [String: StateValue] {
        throw HealthError.unavailable
    }
}
#endif
