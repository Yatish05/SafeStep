import Foundation
import CoreLocation
import MessageUI
import AudioToolbox
import UIKit

/// SOSManager — centralises all SOS logic (GPS, SMS body, haptics).
/// Keeps routing / safety logic untouched and follows MVVM separation.
/// Works 100% offline: GPS via CoreLocation, SMS via MessageUI (cellular).
@MainActor
final class SOSManager: NSObject, ObservableObject {

    @Published var locationStatus: LocationStatus = .notDetermined
    @Published var lastCoordinate: CLLocationCoordinate2D?

    enum LocationStatus {
        case notDetermined, fetching, available, denied, unavailable

        var label: String {
            switch self {
            case .notDetermined: return "Location permission not set"
            case .fetching:      return "Fetching GPS…"
            case .available:     return "GPS ready"
            case .denied:        return "Location access denied"
            case .unavailable:   return "GPS unavailable"
            }
        }

        /// SF Symbol name that represents this status.
        var icon: String {
            switch self {
            case .notDetermined: return "location.slash"
            case .fetching:      return "location.circle"
            case .available:     return "location.fill"
            case .denied:        return "location.slash.fill"
            case .unavailable:   return "antenna.radiowaves.left.and.right.slash"
            }
        }

        /// Colour tint for the status indicator.
        var color: String {
            switch self {
            case .notDetermined, .fetching: return "orange"
            case .available:                return "green"
            case .denied, .unavailable:     return "red"
            }
        }
    }

    private let locationManager = CLLocationManager()
    private let heavyHaptic     = UIImpactFeedbackGenerator(style: .heavy)
    private let rigidHaptic     = UIImpactFeedbackGenerator(style: .rigid)
    private let mediumHaptic    = UIImpactFeedbackGenerator(style: .medium)

    override init() {
        super.init()
        locationManager.delegate        = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter  = 10
        
        heavyHaptic.prepare()
        rigidHaptic.prepare()
        mediumHaptic.prepare()
        
        DispatchQueue.main.async { [weak self] in
            self?.start()
        }
    }

    /// Requests permission and begins location updates.
    func start() {
        let status = locationManager.authorizationStatus
        switch status {
        case .notDetermined:
            locationStatus = .notDetermined
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationStatus = .fetching
            locationManager.startUpdatingLocation()
        case .denied, .restricted:
            locationStatus = .denied
        @unknown default:
            break
        }
    }

    /// Best available coordinate (cached first, then live CLLocationManager value).
    var currentCoordinate: CLLocationCoordinate2D? {
        lastCoordinate ?? locationManager.location?.coordinate
    }

    /// Ready-to-share Apple Maps deep link string, or nil when GPS is unavailable.
    var appleMapsLink: String? {
        guard let coord = currentCoordinate else { return nil }
        let lat = String(format: "%.6f", coord.latitude)
        let lon = String(format: "%.6f", coord.longitude)
        return "https://maps.apple.com/?q=\(lat),\(lon)&ll=\(lat),\(lon)"
    }

    /// Builds the pre-filled SOS SMS body.
    /// Includes real GPS coordinates and a clickable Apple Maps link when available.
    func buildSMSBody() -> String {
        if let coord = currentCoordinate {
            let lat  = String(format: "%.6f", coord.latitude)
            let lon  = String(format: "%.6f", coord.longitude)
            let link = "https://maps.apple.com/?q=\(lat),\(lon)&ll=\(lat),\(lon)"
            return """
            🚨 SOS Alert from SafeStep

            I may need assistance.
            My current location:
            \(link)

            GPS: \(lat), \(lon)
            Please check on me immediately.
            """
        } else {
            return """
            🚨 SOS Alert from SafeStep

            I may need assistance.
            (GPS location unavailable — acquiring signal)
            Please check on me immediately.
            """
        }
    }

    /// Triggers SOS haptic feedback pattern using pre-warmed generators.
    func triggerSOSHaptics() {
        let times: [(Double, UIImpactFeedbackGenerator)] = [
            (0.0,  heavyHaptic), (0.15, heavyHaptic), (0.30, heavyHaptic), // · · ·
            (0.6,  rigidHaptic), (0.85, rigidHaptic), (1.10, rigidHaptic), // — — —
            (1.4,  heavyHaptic), (1.55, heavyHaptic), (1.70, heavyHaptic)  // · · ·
        ]
        for (delay, generator) in times {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                generator.impactOccurred()
            }
        }
    }

    /// Triggers a single tick for the countdown pulse.
    func triggerCountdownTick(intensity: CGFloat = 1.0) {
        mediumHaptic.impactOccurred(intensity: intensity)
    }
    
    /// Prepares haptics for upcoming use.
    func prepareHaptics() {
        mediumHaptic.prepare()
        heavyHaptic.prepare()
        rigidHaptic.prepare()
    }
}

extension SOSManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                self.locationStatus = .fetching
                self.locationManager.startUpdatingLocation()
            case .denied, .restricted:
                self.locationStatus = .denied
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last, loc.horizontalAccuracy >= 0 else { return }
        Task { @MainActor in
            self.lastCoordinate = loc.coordinate
            self.locationStatus = .available
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didFailWithError error: Error) {
        Task { @MainActor in
            if self.lastCoordinate == nil { self.locationStatus = .unavailable }
        }
    }
}
