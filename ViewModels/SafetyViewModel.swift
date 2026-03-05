import Foundation
import MapKit
import CoreLocation
import Combine

struct SafetyFactor: Identifiable {
    let id = UUID()
    let icon: String
    let label: String
    let positive: Bool  // true = good factor, false = risk factor
}

struct SafetyRoute: Identifiable {
    let id = UUID()
    let coordinates: [CLLocationCoordinate2D]
    var safetyScore: Double = 0.0
    var reasons: [String] = []          // Human-readable "why" explanation
    var factors: [SafetyFactor] = []    // Icon badges for the card
    var steps: [String] = []            // Street/node names for offline navigation

    var polyline: MKPolyline {
        MKPolyline(coordinates: coordinates, count: coordinates.count)
    }
}

enum SafetyPOIType: String {
    case policeStation = "Police Station"
    case hospital = "Hospital"
    case fireStation = "Fire Station"
    case cctv = "CCTV Camera"
    
    var icon: String {
        switch self {
        case .policeStation: return "shield.fill"
        case .hospital: return "cross.fill"
        case .fireStation: return "flame.fill"
        case .cctv: return "eye.fill"
        }
    }
    
    var color: String {
        switch self {
        case .policeStation: return "blue"
        case .hospital: return "red"
        case .fireStation: return "orange"
        case .cctv: return "purple"
        }
    }
}

struct SafetyPOI: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
    let type: SafetyPOIType
    let name: String
}

struct Landmark: Codable, Identifiable {
    var id: UUID = UUID()
    let name: String
    let city: String
    let latitude: Double
    let longitude: Double
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// Final ViewModel for SafeStep: Supports exact graph-based routing in Chandigarh.
@MainActor
class SafetyViewModel: ObservableObject {
    @Published var unsafeZones: [UnsafeZone] = []
    @Published var sourceText: String = ""
    @Published var destinationText: String = ""
    @Published var routes: [SafetyRoute] = []
    @Published var isSearching: Bool = false
    @Published var mapRegion: MKCoordinateRegion?
    @Published var mapRegionID = UUID()
    @Published var routePOIs: [SafetyPOI] = []
    @Published var safetyLocations: [SafetyLocation] = []
    @Published var errorMessage: String? = nil
    
    @Published var selectedSource: RoadNode?
    @Published var selectedDestination: RoadNode?
    
    @Published var allPredefinedLocations: [String] = []
    
    private var routingEngine: RoutingEngine?
    let safetyEngine = SafetyEngine()
    let localDataManager: LocalDataManager
    let analyzer: RouteSafetyAnalyzer
    
    /// The safest (highest score) route.
    var bestRoute: SafetyRoute? { routes.max(by: { $0.safetyScore < $1.safetyScore }) }
    
    @Published var emergencyContacts: [String] = {
        let saved = UserDefaults.standard.stringArray(forKey: "emergencyContacts") ?? []
        let filtered = saved.filter { $0.hasPrefix("+91") }
        return filtered   // start with empty list if no valid +91 contacts saved
    }()
    @Published var pastAlerts: [String] = []
    @Published var pastRoutes: [String] = []
    
    private var cancellables = Set<AnyCancellable>()

    private let indianCities: [String: CLLocationCoordinate2D] = [
        "Mumbai": CLLocationCoordinate2D(latitude: 19.0760, longitude: 72.8777),
        "Delhi": CLLocationCoordinate2D(latitude: 28.6139, longitude: 77.2090),
        "Bangalore": CLLocationCoordinate2D(latitude: 12.9716, longitude: 77.5946),
        "Hyderabad": CLLocationCoordinate2D(latitude: 17.3850, longitude: 78.4867),
        "Ahmedabad": CLLocationCoordinate2D(latitude: 23.0225, longitude: 72.5714),
        "Chennai": CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707),
        "Kolkata": CLLocationCoordinate2D(latitude: 22.5726, longitude: 88.3639),
        "Surat": CLLocationCoordinate2D(latitude: 21.1702, longitude: 72.8311),
        "Pune": CLLocationCoordinate2D(latitude: 18.5204, longitude: 73.8567),
        "Jaipur": CLLocationCoordinate2D(latitude: 26.9124, longitude: 75.7873),
        "Lucknow": CLLocationCoordinate2D(latitude: 26.8467, longitude: 80.9462),
        "Kanpur": CLLocationCoordinate2D(latitude: 26.4499, longitude: 80.3319),
        "Nagpur": CLLocationCoordinate2D(latitude: 21.1458, longitude: 79.0882),
        "Indore": CLLocationCoordinate2D(latitude: 22.7196, longitude: 75.8577),
        "Thane": CLLocationCoordinate2D(latitude: 19.2183, longitude: 72.9781),
        "Bhopal": CLLocationCoordinate2D(latitude: 23.2599, longitude: 77.4126),
        "Visakhapatnam": CLLocationCoordinate2D(latitude: 17.6868, longitude: 83.2185),
        "Pimpri-Chinchwad": CLLocationCoordinate2D(latitude: 18.6298, longitude: 73.7997),
        "Patna": CLLocationCoordinate2D(latitude: 25.5941, longitude: 85.1376),
        "Vadodara": CLLocationCoordinate2D(latitude: 22.3072, longitude: 73.1812),
        "Ghaziabad": CLLocationCoordinate2D(latitude: 28.6692, longitude: 77.4538),
        "Ludhiana": CLLocationCoordinate2D(latitude: 30.9010, longitude: 75.8573),
        "Agra": CLLocationCoordinate2D(latitude: 27.1767, longitude: 78.0081),
        "Nashik": CLLocationCoordinate2D(latitude: 19.9975, longitude: 73.7898),
        "Faridabad": CLLocationCoordinate2D(latitude: 28.4089, longitude: 77.3178),
        "Meerut": CLLocationCoordinate2D(latitude: 28.9845, longitude: 77.7064),
        "Rajkot": CLLocationCoordinate2D(latitude: 22.3039, longitude: 70.8022),
        "Kalyan-Dombivli": CLLocationCoordinate2D(latitude: 19.2354, longitude: 73.1296),
        "Vasai-Virar": CLLocationCoordinate2D(latitude: 19.3913, longitude: 72.8397),
        "Varanasi": CLLocationCoordinate2D(latitude: 25.3176, longitude: 82.9739),
        "Srinagar": CLLocationCoordinate2D(latitude: 34.0837, longitude: 74.7973),
        "Aurangabad": CLLocationCoordinate2D(latitude: 19.8762, longitude: 75.3433),
        "Dhanbad": CLLocationCoordinate2D(latitude: 23.7957, longitude: 86.4304),
        "Amritsar": CLLocationCoordinate2D(latitude: 31.6340, longitude: 74.8723),
        "Navi Mumbai": CLLocationCoordinate2D(latitude: 19.0330, longitude: 73.0297),
        "Allahabad": CLLocationCoordinate2D(latitude: 25.4358, longitude: 81.8463),
        "Ranchi": CLLocationCoordinate2D(latitude: 23.3441, longitude: 85.3096),
        "Howrah": CLLocationCoordinate2D(latitude: 22.5851, longitude: 88.3316),
        "Coimbatore": CLLocationCoordinate2D(latitude: 11.0168, longitude: 76.9558),
        "Jabalpur": CLLocationCoordinate2D(latitude: 23.1815, longitude: 79.9864),
        "Gwalior": CLLocationCoordinate2D(latitude: 26.2183, longitude: 78.1828),
        "Vijayawada": CLLocationCoordinate2D(latitude: 16.5062, longitude: 80.6480),
        "Jodhpur": CLLocationCoordinate2D(latitude: 26.2389, longitude: 73.0243),
        "Madurai": CLLocationCoordinate2D(latitude: 9.9252, longitude: 78.1198),
        "Raipur": CLLocationCoordinate2D(latitude: 21.2514, longitude: 81.6296),
        "Kota": CLLocationCoordinate2D(latitude: 25.2138, longitude: 75.8648),
        "Guwahati": CLLocationCoordinate2D(latitude: 26.1158, longitude: 91.7086),
        "Chandigarh": CLLocationCoordinate2D(latitude: 30.7333, longitude: 76.7794),
        "Solapur": CLLocationCoordinate2D(latitude: 17.6599, longitude: 75.9064),
        "Hubli-Dharwad": CLLocationCoordinate2D(latitude: 15.3647, longitude: 75.1240),
        "Bareilly": CLLocationCoordinate2D(latitude: 28.3670, longitude: 79.4304),
        "Moradabad": CLLocationCoordinate2D(latitude: 28.8386, longitude: 78.7733),
        "Mysore": CLLocationCoordinate2D(latitude: 12.2958, longitude: 76.6394),
        "Gurgaon": CLLocationCoordinate2D(latitude: 28.4595, longitude: 77.0266),
        "Aligarh": CLLocationCoordinate2D(latitude: 27.8974, longitude: 78.0880),
        "Jalandhar": CLLocationCoordinate2D(latitude: 31.3260, longitude: 75.5762),
        "Tiruchirappalli": CLLocationCoordinate2D(latitude: 10.7905, longitude: 78.7047),
        "Bhubaneswar": CLLocationCoordinate2D(latitude: 20.2961, longitude: 85.8245),
        "Salem": CLLocationCoordinate2D(latitude: 11.6643, longitude: 78.1460),
        "Warangal": CLLocationCoordinate2D(latitude: 17.9689, longitude: 79.5941),
        "Guntur": CLLocationCoordinate2D(latitude: 16.3067, longitude: 80.4365),
        "Bhiwandi": CLLocationCoordinate2D(latitude: 19.2979, longitude: 73.0463),
        "Saharanpur": CLLocationCoordinate2D(latitude: 29.9640, longitude: 77.5460),
        "Gorakhpur": CLLocationCoordinate2D(latitude: 26.7606, longitude: 83.3731),
        "Bikaner": CLLocationCoordinate2D(latitude: 28.0229, longitude: 73.3119)
    ]

    /// Returns the name of the nearest Indian city — fully offline, runs on any thread.
    nonisolated func nearestCity(to location: CLLocation) -> String {
        let lat = location.coordinate.latitude
        let lon = location.coordinate.longitude
        var closestName = "India"
        var closestDist = Double.infinity
        for (name, coord) in indianCities {
            let dLat = coord.latitude  - lat
            let dLon = coord.longitude - lon
            let dist = dLat * dLat + dLon * dLon
            if dist < closestDist {
                closestDist = dist
                closestName = name
            }
        }
        return closestName
    }

    init() {
        let dm = LocalDataManager()
        self.localDataManager = dm
        self.analyzer = RouteSafetyAnalyzer(dataManager: dm, safetyEngine: self.safetyEngine)
        
        loadData()
        setupTextObservers()
        $emergencyContacts
            .dropFirst()
            .sink { contacts in
                UserDefaults.standard.set(contacts, forKey: "emergencyContacts")
            }
            .store(in: &cancellables)
    }

    private func setupLocationBinding() { }

    private func setupTextObservers() {
        $sourceText
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] _ in self?.clearForNewSearch() }
            .store(in: &cancellables)
            
        $destinationText
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] _ in self?.clearForNewSearch() }
            .store(in: &cancellables)
    }
    
    private func clearForNewSearch() {
        guard !self.isSearching else { return }
        self.routes = []
        self.routePOIs = []
        self.selectedSource = nil
        self.selectedDestination = nil
        self.errorMessage = nil
    }

    func requestPermission() {
    }
    
    private func loadData() {
        if let url = Bundle.main.url(forResource: "UnsafeZones", withExtension: "json") {
            do {
                let data = try Data(contentsOf: url)
                self.unsafeZones = try JSONDecoder().decode([UnsafeZone].self, from: data)
                self.safetyEngine.updateUnsafeZones(self.unsafeZones)
            } catch { 
                print("Failed to decode unsafe zones: \(error)")
                self.errorMessage = "Error loading safety zones: \(error.localizedDescription)"
            }
        }
        
        if let url = Bundle.main.url(forResource: "ChandigarhGraph", withExtension: "json") {
            do {
                let data = try Data(contentsOf: url)
                let graph = try JSONDecoder().decode(RoadGraph.self, from: data)
                self.routingEngine = RoutingEngine(graph: graph)
                self.allPredefinedLocations = routingEngine?.getAllLocationNames() ?? []
            } catch { 
                print("Failed to decode graph: \(error)")
                self.errorMessage = "Error loading offline engine: \(error.localizedDescription)"
            }
        } else {
            self.errorMessage = "ChandigarhGraph.json missing from bundle."
        }
        
        if let url = Bundle.main.url(forResource: "safety_locations", withExtension: "json") {
            do {
                let data = try Data(contentsOf: url)
                self.safetyLocations = try JSONDecoder().decode([SafetyLocation].self, from: data)
            } catch {
                print("Failed to decode safety locations: \(error)")
            }
        }
    }
    
    func clearSelection() {
        selectedSource = nil
        selectedDestination = nil
        sourceText = ""
        destinationText = ""
        routes = []
        routePOIs = []
        errorMessage = nil
    }

    func handleMapTap(at coordinate: CLLocationCoordinate2D) {
        guard let engine = routingEngine else { 
            print("Routing engine not ready")
            return 
        }
        
        let tapLoc = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let nodes = engine.allNodes()
        
        let nearestNode = nodes.min { n1, n2 in
            let loc1 = CLLocation(latitude: n1.lat, longitude: n1.lon)
            let loc2 = CLLocation(latitude: n2.lat, longitude: n2.lon)
            return loc1.distance(from: tapLoc) < loc2.distance(from: tapLoc)
        }
        
        if let node = nearestNode {
            let nodeLoc = CLLocation(latitude: node.lat, longitude: node.lon)
            if nodeLoc.distance(from: tapLoc) > 1000 {
                errorMessage = "Please tap closer to a street or intersection."
                return
            }
        }
        
        guard let node = nearestNode else { return }

        isSearching = true
        defer { isSearching = false }

        if selectedSource == nil {
            selectedSource = node
            sourceText = node.name
            isSearching = false          // allow observer for future edits
            errorMessage = "Now tap your destination on the map"
        } else if selectedDestination == nil {
            selectedDestination = node
            destinationText = node.name
            errorMessage = nil
            isSearching = false
            calculateRoute()
        } else {
            isSearching = false
            clearSelection()
            isSearching = true
            selectedSource = node
            sourceText = node.name
            isSearching = false
            errorMessage = "Source updated. Now tap destination."
        }
    }

    func selectNodeByName(_ name: String, isSource: Bool) {
        guard let engine = routingEngine else { return }
        let nodes = engine.allNodes()
        if let node = nodes.first(where: { $0.name.lowercased() == name.lowercased() }) {
            isSearching = true
            if isSource {
                sourceText = node.name
                selectedSource = node
                isSearching = false
            } else {
                destinationText = node.name
                selectedDestination = node
                isSearching = false
                calculateRoute()
            }
        }
    }

    func calculateRoute() {
        guard let engine = routingEngine else {
            errorMessage = "Offline routing engine not ready."
            return
        }

        let allNodes = engine.allNodes()
        if selectedSource == nil && !sourceText.isEmpty {
            selectedSource = allNodes.first {
                $0.name.lowercased() == sourceText.lowercased()
            }
        }
        if selectedDestination == nil && !destinationText.isEmpty {
            selectedDestination = allNodes.first {
                $0.name.lowercased() == destinationText.lowercased()
            }
        }

        guard let src = selectedSource, let dst = selectedDestination else {
            errorMessage = "Please choose locations from the suggestion list."
            return
        }

        isSearching = true
        errorMessage = nil
        routes    = []
        routePOIs = []

        Task {
            if let nodes = engine.findSafestPath(from: src.id, to: dst.id, safetyEngine: safetyEngine, sensitivity: 0.5) {
                let safetyRoute = buildSafetyRoute(from: nodes)
                
                await MainActor.run {
                    self.routes = [safetyRoute]
                    self.isSearching = false
                    self.pastRoutes.append("\(sourceText) → \(destinationText)")
                    updateMapRegion(for: [safetyRoute])
                }
                await generatePOIs()
            } else {
                await MainActor.run {
                    self.isSearching = false
                    self.errorMessage = "No safe path found between these points."
                }
            }
        }
    }
    
    private func buildSafetyRoute(from nodes: [RoadNode]) -> SafetyRoute {
        let coords = nodes.map { $0.coordinate }
        var route = SafetyRoute(coordinates: coords)

        // Store node names as navigation steps
        route.steps = nodes.map { $0.name }

        // Ask the Analyzer to mathematically calculate the score and POI proximity
        let analysis = analyzer.analyzeSafety(for: coords)
        
        // Populate the route with the real offline math scores
        route.safetyScore = Double(analysis.score)
        route.reasons = analysis.reasons

        // Build the icon badge factors dynamically
        var dynamicFactors: [SafetyFactor] = []
        if analysis.score >= 80 {
            dynamicFactors.append(SafetyFactor(icon: "shield.fill", label: "Safe Path", positive: true))
        } else if analysis.score >= 50 {
            dynamicFactors.append(SafetyFactor(icon: "exclamationmark.triangle.fill", label: "Moderate Risk", positive: false))
        } else {
            dynamicFactors.append(SafetyFactor(icon: "xmark.shield.fill", label: "High Risk Area", positive: false))
        }
        
        if !analysis.policeNear.isEmpty {
            dynamicFactors.append(SafetyFactor(icon: "shield.checkered", label: "Police Nearby", positive: true))
        }
        
        if !analysis.hospitalsNear.isEmpty {
            dynamicFactors.append(SafetyFactor(icon: "cross.fill", label: "Hospital Nearby", positive: true))
        }
        
        route.factors = dynamicFactors

        return route
    }
    
    private func generatePOIs() async {
        guard let best = bestRoute else { return }
        let analysis = analyzer.analyzeSafety(for: best.coordinates)
        
        var foundPOIs: [SafetyPOI] = []
        
        for h in analysis.hospitalsNear {
            foundPOIs.append(SafetyPOI(coordinate: h.coordinate, type: .hospital, name: h.name))
        }
        for p in analysis.policeNear {
            foundPOIs.append(SafetyPOI(coordinate: p.coordinate, type: .policeStation, name: p.name))
        }
        for c in analysis.cctvsNear {
            foundPOIs.append(SafetyPOI(coordinate: c.coordinate, type: .cctv, name: c.name))
        }
        
        await MainActor.run {
            self.routePOIs = foundPOIs
        }
    }
    
    private func updateMapRegion(for routes: [SafetyRoute]) {
        guard !routes.isEmpty else { return }
        var minLat = 90.0; var maxLat = -90.0; var minLon = 180.0; var maxLon = -180.0
        for route in routes {
            for coord in route.coordinates {
                minLat = min(minLat, coord.latitude); maxLat = max(maxLat, coord.latitude)
                minLon = min(minLon, coord.longitude); maxLon = max(maxLon, coord.longitude)
            }
        }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.02, (maxLat - minLat) * 1.5), 
                                    longitudeDelta: max(0.02, (maxLon - minLon) * 1.5))
        self.mapRegion = MKCoordinateRegion(center: center, span: span)
        self.mapRegionID = UUID()
    }
    
    func routeToNearest(_ type: POICategory, from currentLocation: CLLocationCoordinate2D?) {
        guard let current = currentLocation else {
            errorMessage = "Current location unavailable. Cannot route offline."
            return
        }
        
        let targetPOI: OfflinePOI?
        if type == .hospital {
            targetPOI = localDataManager.nearestHospital(to: current)
        } else {
            targetPOI = localDataManager.nearestPoliceStation(to: current)
        }
        
        guard let target = targetPOI, let engine = routingEngine else {
            errorMessage = "No nearby \(type.rawValue) found in offline database."
            return
        }
        
        let nodes = engine.allNodes()
        let currentLoc = CLLocation(latitude: current.latitude, longitude: current.longitude)
        let targetLoc = CLLocation(latitude: target.latitude, longitude: target.longitude)
        
        let srcNode = nodes.min { a, b in
            let locA = CLLocation(latitude: a.lat, longitude: a.lon)
            let locB = CLLocation(latitude: b.lat, longitude: b.lon)
            return currentLoc.distance(from: locA) < currentLoc.distance(from: locB)
        }
        
        let dstNode = nodes.min { a, b in
            let locA = CLLocation(latitude: a.lat, longitude: a.lon)
            let locB = CLLocation(latitude: b.lat, longitude: b.lon)
            return targetLoc.distance(from: locA) < targetLoc.distance(from: locB)
        }
        
        guard let src = srcNode, let dst = dstNode else { return }
        
        isSearching = true
        errorMessage = nil
        routes = []
        routePOIs = []
        sourceText = "My Location"
        destinationText = target.name
        
        Task {
            if let pathNodes = engine.findSafestPath(from: src.id, to: dst.id, safetyEngine: safetyEngine, sensitivity: 0.1) {
                let safetyRoute = buildSafetyRoute(from: pathNodes)
                
                await MainActor.run {
                    self.routes = [safetyRoute]
                    self.isSearching = false
                    updateMapRegion(for: [safetyRoute])
                }
                await generatePOIs()
            } else {
                await MainActor.run {
                    self.isSearching = false
                    self.errorMessage = "No safe path to nearest \(type.rawValue)."
                }
            }
        }
    }
    
    func logEmergency() {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .short
        pastAlerts.append("SOS Triggered at \(formatter.string(from: Date()))")
    }
}

