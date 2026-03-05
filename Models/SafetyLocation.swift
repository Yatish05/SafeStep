import Foundation
import CoreLocation

enum LocationType: String, Codable, CaseIterable {
    case police = "Police"
    case hospital = "Hospital"
    case safeZone = "Safe Zone"
    case cctv = "CCTV Zone"
    
    var symbol: String {
        switch self {
        case .police: return "shield.fill"
        case .hospital: return "cross.case.fill"
        case .safeZone: return "lightbulb.fill"
        case .cctv: return "eye.fill"
        }
    }
}

struct SafetyLocation: Identifiable, Codable {
    let id: UUID
    let name: String
    let type: LocationType
    let latitude: Double
    let longitude: Double
    let description: String
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
