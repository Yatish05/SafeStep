import Foundation
import CoreLocation

enum POICategory: String, Codable {
    case hospital = "Hospital"
    case police = "Police"
    case cctv = "CCTV"
}

struct OfflinePOI: Codable, Identifiable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double
    let category: POICategory
    let priorityLevel: Int // 1 (High) to 3 (Low)
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
