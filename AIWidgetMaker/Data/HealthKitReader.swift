import Foundation
#if ENABLE_HEALTHKIT
import HealthKit
#endif
import SharedKit

// Main-app wrapper delegating to SharedKit's HealthKitSnapshotReader so both the
// app and WidgetKit extension share identical HealthKit unit safety & auth checks.
public struct HealthKitReader: Sendable {
    #if ENABLE_HEALTHKIT
    public static let readTypes = HealthKitSnapshotReader.readTypes
    #endif
    public typealias HealthError = HealthKitSnapshotReader.HealthError

    public init() {}

    public static var isAvailable: Bool { HealthKitSnapshotReader.isAvailable }
    public static func hasRequestedReadAccess() async -> Bool { await HealthKitSnapshotReader.hasRequestedReadAccess() }
    #if ENABLE_HEALTHKIT
    public static func unit(for identifier: HKQuantityTypeIdentifier) -> HKUnit { HealthKitSnapshotReader.unit(for: identifier) }
    public static func extractValue(from quantity: HKQuantity?, unit: HKUnit) -> Double { HealthKitSnapshotReader.extractValue(from: quantity, unit: unit) }
    #endif

    public func fetchTodayMetrics() async throws -> (steps: Int, activeKcal: Double) {
        try await HealthKitSnapshotReader().fetchTodayMetrics(requestIfNeeded: true)
    }

    public func fetchTodayMetricsWithoutRequest() async throws -> (steps: Int, activeKcal: Double) {
        try await HealthKitSnapshotReader().fetchTodayMetrics(requestIfNeeded: false)
    }

    public func requestReadAuthorization() async -> Bool {
        await HealthKitSnapshotReader().requestReadAuthorization()
    }

    public func snapshot(cached: WidgetSnapshot) async -> WidgetSnapshot {
        await HealthKitSnapshotReader().snapshot(cached: cached)
    }

    public func snapshot(cached: WidgetSnapshot, metrics: (steps: Int, activeKcal: Double)) -> WidgetSnapshot {
        HealthKitSnapshotReader().snapshot(cached: cached, metrics: metrics)
    }
}
