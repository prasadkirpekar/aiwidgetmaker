import Foundation
import SharedKit

#if ENABLE_LOCATION
import CoreLocation

// LLD §9.2G.2 — Location Services: rounded (~1km) coordinates ONLY, stored in
// App Group defaults for the Open-Meteo fetcher. Precise location never leaves
// the device and is never written to snapshots.
public final class LocationReader: NSObject, CLLocationManagerDelegate, @unchecked Sendable {
    public enum LocationError: Error, Equatable {
        case denied
        case unavailable
    }

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation, Error>?

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    public static var authorizationStatus: CLAuthorizationStatus { CLLocationManager().authorizationStatus }
    public static var isDenied: Bool { authorizationStatus == .denied }
    public static var isAuthorized: Bool {
        let s = CLLocationManager().authorizationStatus
        return s == .authorizedWhenInUse || s == .authorizedAlways
    }

    /// Requests When-In-Use permission if not yet determined, then a one-shot
    /// location fix. Throws `.denied` if the user declines / permission was denied.
    public func requestLocationOnce(timeout: TimeInterval = 10) async throws -> CLLocation {
        if CLLocationManager().authorizationStatus == .denied || CLLocationManager().authorizationStatus == .restricted {
            throw LocationError.denied
        }
        return try await withCheckedThrowingContinuation { cont in
            self.continuation = cont
            switch CLLocationManager().authorizationStatus {
            case .notDetermined:
                manager.requestWhenInUseAuthorization()
            case .authorizedWhenInUse, .authorizedAlways:
                manager.requestLocation()
            default:
                resumeThrowing(LocationError.denied)
            }
            Task {
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                self.resumeThrowing(LocationError.unavailable)
            }
        }
    }

    private func resumeThrowing(_ error: Error) {
        guard let cont = continuation else { return }
        continuation = nil
        cont.resume(throwing: error)
    }
    private func resumeReturning(_ loc: CLLocation) {
        guard let cont = continuation else { return }
        continuation = nil
        cont.resume(returning: loc)
    }

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        } else if status == .denied || status == .restricted {
            resumeThrowing(LocationError.denied)
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        resumeReturning(loc)
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if let ce = error as? CLError, ce.code == .denied {
            resumeThrowing(LocationError.denied)
        }
        // transient .locationUnknown: keep waiting for a fix/timeout
    }

    /// Stores only ~1km-rounded coordinates (2 decimal places) in App Group defaults.
    public static func storeRounded(coordinate: CLLocationCoordinate2D) {
        AppGroupStore.defaults.set(OpenMeteoClient.rounded(coordinate.latitude), forKey: "weatherLat")
        AppGroupStore.defaults.set(OpenMeteoClient.rounded(coordinate.longitude), forKey: "weatherLon")
    }
    public static var storedRoundedCoordinate: (lat: Double, lon: Double)? {
        let d = AppGroupStore.defaults
        guard d.object(forKey: "weatherLat") != nil, d.object(forKey: "weatherLon") != nil else { return nil }
        return (d.double(forKey: "weatherLat"), d.double(forKey: "weatherLon"))
    }
}
#else
// Deferred to v1.2 — zero CoreLocation symbols linked in v1.0 binary.
public final class LocationReader: @unchecked Sendable {
    public enum LocationError: Error, Equatable {
        case denied
        case unavailable
    }

    public init() {}

    public static var isDenied: Bool { false }
    public static var isAuthorized: Bool { false }
    public static var storedRoundedCoordinate: (lat: Double, lon: Double)? { nil }
}
#endif
