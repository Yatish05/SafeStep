import Foundation
import CoreLocation

struct RoadNode: Codable, Identifiable, Hashable {
    let id: String
    let lat: Double
    let lon: Double
    let name: String
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: RoadNode, rhs: RoadNode) -> Bool {
        lhs.id == rhs.id
    }
}

struct RoadEdge: Codable, Identifiable {
    let id: String
    let from: String
    let to: String
    let distance: Double // in km
}

struct RoadGraph: Codable {
    let nodes: [RoadNode]
    let edges: [RoadEdge]
}
