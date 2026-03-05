import Foundation
import CoreLocation
import Combine

/// A standalone manager for handling device location updates and permissions.
/// Decoupled from the ViewModel for better modularity and testability.
@MainActor
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()

    @Published var lastLocation: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus
    /// Directly accesses the OS-cached location — available even before delegate fires
    var rawLocation: CLLocation? { manager.location }

    override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 25 // City-level accuracy — no need to update more often
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
        // We wait for the delegate callback to confirm authorization first.
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in
            self.lastLocation = last
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            self.applyAuthorizationStatus(status)
        }
    }

    /// Starts or stops location updates based on the current authorization status.
    /// Must be called on the MainActor so that `self.manager` is accessed safely.
    private func applyAuthorizationStatus(_ status: CLAuthorizationStatus) {
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
            if lastLocation == nil, let cached = manager.location {
                lastLocation = cached
            }
        case .denied, .restricted:
            manager.stopUpdatingLocation()
        default:
            break
        }
    }
}
