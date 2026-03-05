import Foundation
import CoreLocation
import MapKit

struct PredefinedRoute: Identifiable {
    let id = UUID()
    let destinationName: String
    let coordinates: [CLLocationCoordinate2D]
    var safetyScore: Double = 0.0
    
    var polyline: MKPolyline {
        MKPolyline(coordinates: coordinates, count: coordinates.count)
    }
}
