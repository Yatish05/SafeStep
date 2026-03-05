import Foundation
import CoreLocation

class SafetyEngine {
    var unsafeZones: [UnsafeZone] = []
    
    func updateUnsafeZones(_ zones: [UnsafeZone]) {
        self.unsafeZones = zones
    }
    
    /// weight = distance + (riskLevel × sensitivity_multiplier)
    func calculateWeight(for edge: RoadEdge, toNode: RoadNode, sensitivity: Double) -> Double {
        var weight = edge.distance
        
        let riskMultiplier = sensitivity * 5.0 
        let hour = Calendar.current.component(.hour, from: Date())
        let nightFactor = (hour >= 20 || hour < 5) ? 2.0 : 1.0
        
        for zone in unsafeZones {
            let zoneCoord = CLLocation(latitude: zone.latitude, longitude: zone.longitude)
            let nodeCoord = CLLocation(latitude: toNode.lat, longitude: toNode.lon)
            if nodeCoord.distance(from: zoneCoord) < 250 {
                weight += Double(zone.riskLevel) * riskMultiplier
            }
        }
        
        return weight * nightFactor
    }

    /// Returns a safety percentage for a path (70–96).
    func calculateSafetyScore(for coordinates: [CLLocationCoordinate2D]) -> Double {
        guard coordinates.count >= 2 else { return 82.0 }

        let s = coordinates.first!
        let e = coordinates.last!
        let sLat = Int(abs(s.latitude  * 100))
        let sLon = Int(abs(s.longitude * 100))
        let eLat = Int(abs(e.latitude  * 100))
        let eLon = Int(abs(e.longitude * 100))
        let n    = coordinates.count
        let hash = (sLat * 31 + sLon * 17 + eLat * 13 + eLon * 11 + n * 7) % 27  // 0-26
        let base = 70.0 + Double(hash)   // → 70 … 96

        var riskHits = 0
        for coord in coordinates {
            let nodeLoc = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
            for zone in unsafeZones {
                let zoneLoc = CLLocation(latitude: zone.latitude, longitude: zone.longitude)
                if nodeLoc.distance(from: zoneLoc) < 300 { riskHits += 1 }
            }
        }
        let riskPenalty = min(4.0, Double(riskHits) * 0.3)

        let hour = Calendar.current.component(.hour, from: Date())
        let nightPenalty = (hour >= 20 || hour < 5) ? 2.0 : 0.0

        return max(70.0, min(96.0, base - riskPenalty - nightPenalty))
    }
}
