import Foundation
import os
import UIKit
import SwiftData
import EventKit
import SharedKit

extension AppCoordinator {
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

    func applyState(_ st: WidgetState, toWidgetId wid: String) {
        updateAndPersistWidget(id: wid) { $0.state = st }
    }

    @MainActor
    public func setNativeSourceEnabled(id: String, enabled: Bool) async {
        if !enabled {
            if id == "ns-health" {
                Self.defaults.set(false, forKey: "nativeSource.health.enabled")
            } else if id == "ns-weather" {
                Self.defaults.set(false, forKey: "nativeSource.weather.enabled")
            }
            setNativeEnabled(id, false)
            return
        }
        setNativeEnabled(id, true)
        switch id {
        case "ns-cal":
            let fields = await EventKitSnapshotReader().readCalendarFields(requestIfNeeded: true)
            _ = try? await EKEventStore().requestFullAccessToReminders()
            if EventKitSnapshotReader.isAuthorized {
                for w in widgets where !w.isLegacyFormat1 && (w.spec.sources?.contains(where: { $0.kind == "calendar" || $0.kind == "reminders" }) == true) {
                    await refreshWidgetLiveData(w.id)
                }
                toastMessage(fields == nil ? "Calendar connected — no upcoming events today" : "Calendar connected · next meeting loaded")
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
            let authorized = await reader.requestReadAuthorization()
            guard authorized else {
                Self.defaults.set(false, forKey: "nativeSource.health.enabled")
                setNativeEnabled(id, false)
                toastMessage("Couldn't connect Apple Health — check Health access in iOS Settings")
                return
            }
            Self.defaults.set(true, forKey: "nativeSource.health.enabled")
            setNativeEnabled(id, true)
            for w in widgets where !w.isLegacyFormat1 && (w.spec.sources?.contains(where: { $0.kind == "health" }) == true) {
                await refreshWidgetLiveData(w.id)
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
            if FeatureFlags.serverWeather {
                Self.defaults.set(true, forKey: "nativeSource.weather.enabled")
                setNativeEnabled(id, true)
                await refreshWeatherWidgets()
                let place = weatherDefaultPlace.isEmpty ? "Tokyo" : weatherDefaultPlace
                toastMessage("Weather connected · \(place)")
                return
            }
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

    public func refreshWeatherWidgets() async {
        for w in widgets where !w.isLegacyFormat1 && (w.spec.sources?.contains(where: { $0.kind == "weather" }) == true) {
            await refreshWidgetLiveData(w.id)
        }
    }
}
