import Foundation
import CoreLocation

struct UnsafeZone: Codable, Identifiable {
    var id: UUID = UUID()
    let latitude: Double
    let longitude: Double
    let riskLevel: Int // 1-10
    let name: String?
    
    enum CodingKeys: String, CodingKey {
        case latitude, longitude, riskLevel, name
    }
    
    var radius: Double { 1000.0 } // Default 1km radius
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
    
    var center: CLLocationCoordinate2D {
        coordinate
    }
}
