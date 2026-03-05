import Foundation
import CoreLocation

@MainActor
class LocalDataManager: ObservableObject {
    @Published var hospitals: [OfflinePOI] = []
    @Published var policeStations: [OfflinePOI] = []
    @Published var cctvZones: [OfflinePOI] = []
    
    init() {
        loadAllData()
    }
    
    func loadAllData() {
        hospitals = loadJSON("hospitals.json")
        policeStations = loadJSON("police_stations.json")
        cctvZones = loadJSON("cctv_zones.json")
    }
    
    private func loadJSON(_ filename: String) -> [OfflinePOI] {
        guard let url = Bundle.main.url(forResource: filename, withExtension: nil) else {
            print("Failed to locate \(filename) in bundle.")
            return []
        }
        
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([OfflinePOI].self, from: data)
        } catch {
            print("Failed to decode \(filename): \(error)")
            return []
        }
    }
    
    /// Find the absolute closest hospital to a given coordinate
    func nearestHospital(to coordinate: CLLocationCoordinate2D) -> OfflinePOI? {
        findNearest(in: hospitals, to: coordinate)
    }
    
    /// Find the absolute closest police station to a given coordinate
    func nearestPoliceStation(to coordinate: CLLocationCoordinate2D) -> OfflinePOI? {
        findNearest(in: policeStations, to: coordinate)
    }
    
    private func findNearest(in collection: [OfflinePOI], to coord: CLLocationCoordinate2D) -> OfflinePOI? {
        let reference = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
        return collection.min { a, b in
            let locA = CLLocation(latitude: a.latitude, longitude: a.longitude)
            let locB = CLLocation(latitude: b.latitude, longitude: b.longitude)
            return reference.distance(from: locA) < reference.distance(from: locB)
        }
    }
}
