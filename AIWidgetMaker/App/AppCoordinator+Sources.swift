import Foundation
import os
import UIKit
import SwiftData
import EventKit
import SharedKit

extension AppCoordinator {
    // MARK: On-device native sources — real permission flows (LLD §9.2G.2)
    // Toggles reflect ACTUAL iOS authorization, never a stored bool alone:
    // enabling prompts via EventKit / HealthKit / CoreLocation the first time,
    // denial reverts the toggle, and a previously-denied source deep-links to
    // iOS Settings (iOS never re-prompts after denial).

    public func refreshNativePermissionStates() {
        setNativeEnabled("ns-cal", EventKitSnapshotReader.isAuthorized)
        if FeatureFlags.healthKit {
            let healthPref = Self.defaults.bool(forKey: "nativeSource.health.enabled")
            setNativeEnabled("ns-health", HealthKitReader.isAvailable && healthPref)
            if HealthKitReader.isAvailable && healthPref {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if await !HealthKitReader.hasRequestedReadAccess() {
                        Self.defaults.set(false, forKey: "nativeSource.health.enabled")
                        self.setNativeEnabled("ns-health", false)
                    }
                }
            }
        }
        if FeatureFlags.locationWeather {
            setNativeEnabled("ns-loc", LocationReader.isAuthorized)
        }
    }

    func setNativeEnabled(_ id: String, _ value: Bool) {
        if let i = nativeSources.firstIndex(where: { $0.id == id }) { nativeSources[i].enabled = value }
    }

    func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }

    func applySnapshot(_ snap: WidgetSnapshot, toWidgetId wid: String) {
        updateAndPersistWidget(id: wid) { $0.snapshot = snap }
    }

    @MainActor
    public func setNativeSourceEnabled(id: String, enabled: Bool) async {
        if !enabled {
            if id == "ns-health" {
                Self.defaults.set(false, forKey: "nativeSource.health.enabled")
            }
            setNativeEnabled(id, false)
            return
        }
        setNativeEnabled(id, true) // optimistic; reverted below on denial
        switch id {
        case "ns-cal":
            // Calendar (prompt #1 via reader) + Reminders (prompt #2, best-effort).
            let snap = await EventKitSnapshotReader().nextMeetingSnapshot()
            _ = try? await EKEventStore().requestFullAccessToReminders()
            if EventKitSnapshotReader.isAuthorized {
                if let snap {
                    for w in widgets where w.spec.dataSourceBindings.contains(where: { $0.sourceType == .eventKit }) {
                        var s = snap
                        s.widgetId = w.id
                        applySnapshot(s, toWidgetId: w.id)
                    }
                }
                toastMessage(snap == nil ? "Calendar connected — no upcoming events today" : "Calendar connected · next meeting loaded")
            } else {
                setNativeEnabled(id, false)
                toastMessage("Calendar access denied — enable AI Widget Maker in iOS Settings")
            }
        case "ns-health":
            guard FeatureFlags.healthKit else { setNativeEnabled(id, false); return }
            let reader = HealthKitReader()
            guard HealthKitReader.isAvailable else {
                Self.defaults.set(false, forKey: "nativeSource.health.enabled")
                setNativeEnabled(id, false)
                toastMessage("Apple Health is unavailable on this device")
                return
            }
            // Authorization and data fetch are separate: enable the source as
            // soon as authorization completes, even if today's query has no
            // data yet (or the database is briefly inaccessible).
            let authorized = await reader.requestReadAuthorization()
            guard authorized else {
                Self.defaults.set(false, forKey: "nativeSource.health.enabled")
                setNativeEnabled(id, false)
                toastMessage("Couldn't connect Apple Health — check Health access in iOS Settings")
                return
            }
            Self.defaults.set(true, forKey: "nativeSource.health.enabled")
            setNativeEnabled(id, true)
            let metrics = (try? await reader.fetchTodayMetricsWithoutRequest()) ?? (steps: 0, activeKcal: 0)
            for w in widgets where w.spec.dataSourceBindings.contains(where: { $0.sourceType == .healthKit }) {
                let snap = reader.snapshot(cached: w.snapshot, metrics: metrics)
                applySnapshot(snap, toWidgetId: w.id)
            }
            toastMessage("Apple Health connected · steps sync while iPhone is unlocked")
        case "ns-loc":
            guard FeatureFlags.locationWeather else { setNativeEnabled(id, false); return }
            #if ENABLE_LOCATION
            do {
                let loc = try await LocationReader().requestLocationOnce()
                LocationReader.storeRounded(coordinate: loc.coordinate)
                toastMessage("Location connected (rounded ~1 km for weather only)")
                if nativeSources.first(where: { $0.id == "ns-weather" })?.enabled == true {
                    await refreshWeatherWidgets()
                }
            } catch {
                if LocationReader.isAuthorized {
                    // Permission was granted but no fix arrived (e.g. Simulator
                    // with no simulated location): the source is connected,
                    // weather just falls back to template data until a fix.
                    setNativeEnabled(id, true)
                    toastMessage("Location connected (rounded ~1 km for weather only)")
                    if nativeSources.first(where: { $0.id == "ns-weather" })?.enabled == true {
                        await refreshWeatherWidgets()
                    }
                } else {
                    setNativeEnabled(id, false)
                    toastMessage("Location not granted — weather will use template data")
                }
            }
            #else
            setNativeEnabled(id, false)
            toastMessage("Location weather is coming in a future update")
            #endif
        case "ns-weather":
            guard FeatureFlags.locationWeather else { setNativeEnabled(id, false); return }
            if LocationReader.storedRoundedCoordinate != nil {
                await refreshWeatherWidgets()
                toastMessage("Weather refreshed")
            } else {
                toastMessage("Weather on — enable Location above for local forecasts, or template data is used")
            }
        default:
            break
        }
    }

    /// Fetches Open-Meteo with the stored ~1km-rounded coordinates and updates
    /// any weather-bound widget. No-op without coordinates (no prompt here).
    public func refreshWeatherWidgets() async {
        guard let coords = LocationReader.storedRoundedCoordinate else { return }
        do {
            let forecast = try await OpenMeteoClient().fetch(latitude: coords.lat, longitude: coords.lon)
            for w in widgets where w.spec.dataSourceBindings.contains(where: { $0.sourceType == .openMeteo }) {
                var snap = w.snapshot
                snap.strings["kicker"] = forecast.summaryLine
                snap.strings["headline"] = forecast.bestHourLabel ?? snap.strings["headline"] ?? "Run Window"
                snap.updatedAt = Date()
                applySnapshot(snap, toWidgetId: w.id)
            }
        } catch {
            toastMessage("Weather refresh failed — cached forecast kept")
        }
    }

}
