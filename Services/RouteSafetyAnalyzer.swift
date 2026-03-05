import Foundation
import CoreLocation
import SwiftUI

enum SafetyLevel {
    case safe
    case moderate
    case risky
    
    var color: Color {
        switch self {
        case .safe: return .green
        case .moderate: return .yellow
        case .risky: return .red
        }
    }
    
    var label: String {
        switch self {
        case .safe: return "Safe"
        case .moderate: return "Moderate"
        case .risky: return "Risky"
        }
    }
}

struct SafetyAnalysisResult {
    let score: Int // 0-100
    let level: SafetyLevel
    let reasons: [String]
    let hospitalsNear: [OfflinePOI]
    let policeNear: [OfflinePOI]
    let cctvsNear: [OfflinePOI]
}

@MainActor
class RouteSafetyAnalyzer {
    private let dataManager: LocalDataManager
    private let safetyEngine: SafetyEngine // For legacy unsafe zone definitions
    
    // Distances in meters
    private let hospitalRadius: Double = 500.0
    private let policeRadius: Double = 700.0
    private let cctvRadius: Double = 300.0
    
    init(dataManager: LocalDataManager, safetyEngine: SafetyEngine) {
        self.dataManager = dataManager
        self.safetyEngine = safetyEngine
    }
    
    func analyzeSafety(for routeCoordinates: [CLLocationCoordinate2D]) -> SafetyAnalysisResult {
        guard !routeCoordinates.isEmpty else {
            return SafetyAnalysisResult(score: 0, level: .risky, reasons: [], hospitalsNear: [], policeNear: [], cctvsNear: [])
        }
        
        var nearbyHospitals: Set<String> = []
        var nearbyPolice: Set<String> = []
        var nearbyCCTVs: Set<String> = []
        
        var collectedHospitals: [OfflinePOI] = []
        var collectedPolice: [OfflinePOI] = []
        var collectedCCTVs: [OfflinePOI] = []
        
        var riskHits = 0
        
        let step = max(1, routeCoordinates.count / 15) 
        var scanPoints: [CLLocationCoordinate2D] = []
        
        for i in stride(from: 0, to: routeCoordinates.count, by: step) {
            scanPoints.append(routeCoordinates[i])
        }
        if let last = routeCoordinates.last {
            scanPoints.append(last)
        }
        
        for coord in scanPoints {
            let scanLoc = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
            
            for h in dataManager.hospitals {
                let hLoc = CLLocation(latitude: h.latitude, longitude: h.longitude)
                if scanLoc.distance(from: hLoc) <= hospitalRadius {
                    if !nearbyHospitals.contains(h.id) {
                        nearbyHospitals.insert(h.id)
                        collectedHospitals.append(h)
                    }
                }
            }
            
            for p in dataManager.policeStations {
                let pLoc = CLLocation(latitude: p.latitude, longitude: p.longitude)
                if scanLoc.distance(from: pLoc) <= policeRadius {
                    if !nearbyPolice.contains(p.id) {
                        nearbyPolice.insert(p.id)
                        collectedPolice.append(p)
                    }
                }
            }
            
            for c in dataManager.cctvZones {
                let cLoc = CLLocation(latitude: c.latitude, longitude: c.longitude)
                if scanLoc.distance(from: cLoc) <= cctvRadius {
                    if !nearbyCCTVs.contains(c.id) {
                        nearbyCCTVs.insert(c.id)
                        collectedCCTVs.append(c)
                    }
                }
            }
            
            let unsafeZonesDict = safetyEngine.unsafeZones
            for zone in unsafeZonesDict {
                let zLoc = CLLocation(latitude: zone.latitude, longitude: zone.longitude)
                if scanLoc.distance(from: zLoc) < 300 {
                    riskHits += zone.riskLevel
                }
            }
        }
        
        // 2. Mathematically Combine the Score
        var rawScore = 75.0
        
        rawScore += Double(nearbyHospitals.count) * 4.0
        rawScore += Double(nearbyPolice.count) * 5.0
        rawScore += Double(nearbyCCTVs.count) * 3.0
        
        rawScore -= Double(riskHits) * 2.5
        
        let hour = Calendar.current.component(.hour, from: Date())
        if hour >= 20 || hour < 5 {
            rawScore -= 12.0 // Heavy deduction at night
        }
        
        let finalScore = Int(max(0, min(100, rawScore)))
        
        let level: SafetyLevel
        if finalScore >= 80 {
            level = .safe
        } else if finalScore >= 50 {
            level = .moderate
        } else {
            level = .risky
        }
        
        var reasons: [String] = []
        if !collectedPolice.isEmpty { reasons.append("Path benefits from nearby help points") }
        if !collectedHospitals.isEmpty { reasons.append("Medical support available along route") }
        if !collectedCCTVs.isEmpty { reasons.append("Monitored for your protection") }
        if riskHits > 0 { reasons.append("Stay on well-lit main roads") }
        if hour >= 20 || hour < 5 { reasons.append("Extra caution suggested for night travel") }
        
        return SafetyAnalysisResult(
            score: finalScore,
            level: level,
            reasons: reasons.isEmpty ? ["Secure offline route calculation"] : reasons,
            hospitalsNear: collectedHospitals,
            policeNear: collectedPolice,
            cctvsNear: collectedCCTVs
        )
    }
}
