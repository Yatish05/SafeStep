import SwiftUI
import MapKit

struct MapView: View {
    @ObservedObject var viewModel: SafetyViewModel
    @State private var cameraPosition: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 30.7333, longitude: 76.7794),
        span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
    ))
    @State private var hasZoomedToUser = false
    @State private var selectedRouteIndex: Int? = nil
    @State private var sheetHeight: SheetState = .expanded
    @State private var dragOffset: CGFloat = 0
    @State private var showingNavigation = false
    @FocusState private var focusedField: Field?

    enum Field { case source, destination }
    enum SheetState { case expanded, minimized, hidden }

    var body: some View {
        MapReader { proxy in
            ZStack(alignment: .bottom) {
                Map(position: $cameraPosition) {
                    if let src = viewModel.selectedSource {
                        Annotation("Start", coordinate: src.coordinate) {
                            SelectionMarker(color: .blue, icon: "circle.fill")
                        }
                    }
                    if let dst = viewModel.selectedDestination {
                        Annotation("End", coordinate: dst.coordinate) {
                            SelectionMarker(color: .green, icon: "mappin.fill")
                        }
                    }
                    ForEach(viewModel.routes) { route in
                        MapPolyline(coordinates: route.coordinates)
                            .stroke(.green.opacity(0.25), style: StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))
                        MapPolyline(coordinates: route.coordinates)
                            .stroke(.green, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                        ForEach(routeArrows(for: route), id: \.id) { arrow in
                            Annotation("", coordinate: arrow.coordinate) {
                                RouteArrowMarker(bearing: arrow.bearing)
                            }
                        }
                        ForEach(routeWaypoints(for: route), id: \.id) { wp in
                            Annotation("", coordinate: wp.coordinate) {
                                WaypointDot()
                            }
                        }
                        if let midpoint = routeMidpoint(for: route) {
                            Annotation("", coordinate: midpoint) {
                                RouteMidpointBadge(route: route)
                            }
                        }
                        ForEach(routeSafetyIcons(for: route), id: \.id) { icon in
                            Annotation("", coordinate: icon.coordinate) {
                                RouteSafetyIconMarker(kind: icon.kind)
                            }
                        }
                    }
                    ForEach(viewModel.unsafeZones) { zone in
                        MapCircle(center: zone.center, radius: zone.radius)
                            .foregroundStyle(.red.opacity(0.12))
                            .stroke(.red.opacity(0.4), lineWidth: 1)
                    }
                    ForEach(viewModel.routePOIs) { poi in
                        Annotation(poi.name, coordinate: poi.coordinate) {
                            POIMarker(poi: poi)
                        }
                    }
                }
                .mapStyle(.standard(pointsOfInterest: .excludingAll, showsTraffic: false))
                .colorScheme(.dark)
                .onTapGesture { screenPoint in
                    focusedField = nil
                    if let coordinate = proxy.convert(screenPoint, from: .local) {
                        viewModel.handleMapTap(at: coordinate)
                    }
                }
                .mapControls {
                    MapCompass()
                    MapScaleView()
                }
                .ignoresSafeArea()
                .onChange(of: viewModel.mapRegionID) { _, _ in
                    if let region = viewModel.mapRegion {
                        withAnimation(.easeInOut(duration: 0.6)) { cameraPosition = .region(region) }
                    }
                }

                VStack {
                    VStack(spacing: 0) {
                        HStack {
                            HStack(spacing: 6) {
                                Circle().fill(Color.green).frame(width: 5, height: 5)
                                    .shadow(color: .green.opacity(0.5), radius: 3)
                                Text("CHANDIGARH ACTIVE REGION")
                                    .font(.system(size: 9, weight: .black)).kerning(0.5)
                                    .foregroundColor(.white.opacity(0.7))
                            }
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Color.white.opacity(0.05)).clipShape(Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 0.5))
                            Spacer()
                            Button { viewModel.clearSelection() } label: {
                                Text("CLEAR").font(.system(size: 8, weight: .bold))
                                    .foregroundColor(.white.opacity(0.5))
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(Color.white.opacity(0.1)).clipShape(Capsule())
                            }
                        }
                        .padding(.bottom, 16)
                        
                        VStack(spacing: 12) {
                            SelectionRow(title: "Source", text: $viewModel.sourceText,
                                       placeholder: "Search or tap map for Start",
                                       color: .blue, icon: "circle.fill",
                                       isSelected: !viewModel.sourceText.isEmpty,
                                       isFocused: focusedField == .source,
                                       onTap: { focusedField = .source })
                            .focused($focusedField, equals: .source)
                            
                            LocationSuggestions(
                                text: $viewModel.sourceText, 
                                isFocused: focusedField == .source,
                                suggestions: viewModel.allPredefinedLocations
                            ) {
                                viewModel.selectNodeByName(viewModel.sourceText, isSource: true)
                                focusedField = nil
                            }
                            
                            SelectionRow(title: "Destination", text: $viewModel.destinationText,
                                       placeholder: "Search or tap map for End",
                                       color: .green, icon: "mappin.fill",
                                       isSelected: !viewModel.destinationText.isEmpty,
                                       isFocused: focusedField == .destination,
                                       onTap: { focusedField = .destination })
                            .focused($focusedField, equals: .destination)

                            LocationSuggestions(
                                text: $viewModel.destinationText, 
                                isFocused: focusedField == .destination,
                                suggestions: viewModel.allPredefinedLocations
                            ) {
                                viewModel.selectNodeByName(viewModel.destinationText, isSource: false)
                                focusedField = nil
                            }
                        }
                        
                        Text("Note: Routing is exclusively supported in Chandigarh only")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.4))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .padding(.top, 14)
                        
                        if !viewModel.sourceText.isEmpty && !viewModel.destinationText.isEmpty {
                            Button {
                                viewModel.calculateRoute()
                                withAnimation(.spring()) {
                                    sheetHeight = .expanded
                                }
                                focusedField = nil
                            } label: {
                                HStack {
                                    Image(systemName: "sparkles")
                                    Text("Find Safest Path").font(.system(size: 15, weight: .bold))
                                }
                                .foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 14)
                                .background(LinearGradient(colors: [.blue, .teal], startPoint: .leading, endPoint: .trailing))
                                .cornerRadius(14).shadow(color: .blue.opacity(0.3), radius: 10, y: 4)
                            }
                            .padding(.top, 16)
                        }
                        
                        if let error = viewModel.errorMessage {
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.triangle.fill").font(.caption).foregroundColor(.orange)
                                Text(error).font(.caption).bold().foregroundColor(.white.opacity(0.9))
                            }
                            .padding(.top, 12)
                        }
                    }
                    .padding(20).background(.ultraThinMaterial).cornerRadius(22)
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.12), lineWidth: 1))
                    .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
                }
                .padding(.horizontal, 16).padding(.top, 12)
                .frame(maxHeight: .infinity, alignment: .top)

                if !viewModel.routes.isEmpty && focusedField == nil {
                    bottomSheet
                        .offset(y: sheetOffset)
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    let delta = value.translation.height
                                    if delta > 0 { dragOffset = delta }
                                }
                                .onEnded { value in
                                    let velocity = value.translation.height
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                                        if velocity > 120 {
                                            sheetHeight = .minimized
                                        } else if velocity < -80 {
                                            sheetHeight = .expanded
                                        }
                                        dragOffset = 0
                                    }
                                }
                        )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .sheet(isPresented: $showingNavigation) {
            if let route = viewModel.bestRoute {
                OfflineNavigationView(
                    route: route,
                    source: viewModel.sourceText,
                    destination: viewModel.destinationText
                )
            }
        }

    }

    private var sheetOffset: CGFloat {
        switch sheetHeight {
        case .expanded:  return dragOffset
        case .minimized: return 280 + dragOffset
        case .hidden:    return 0 // unused, kept for enum completeness
        }
    }

    private var bottomSheet: some View {
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                Capsule()
                    .fill(Color.white.opacity(0.3))
                    .frame(width: 40, height: 4)
                    .padding(.top, 10)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Route Found")
                            .font(.headline).foregroundColor(.white)
                        Text("\(viewModel.sourceText)  →  \(viewModel.destinationText)")
                            .font(.caption).foregroundColor(.white.opacity(0.45)).lineLimit(1)
                    }
                    Spacer()
                    Button {
                        withAnimation(.spring()) {
                            sheetHeight = sheetHeight == .expanded ? .minimized : .expanded
                        }
                    } label: {
                        Image(systemName: sheetHeight == .expanded ? "chevron.down.circle.fill" : "chevron.up.circle.fill")
                            .font(.title3).foregroundColor(.white.opacity(0.4))
                    }
                }
                .padding(.horizontal, 18).padding(.top, 8)
            }

            if sheetHeight == .expanded, let route = viewModel.bestRoute {
                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.shield.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.green)
                                Text("Safest Path Found")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.green)
                            }
                            Spacer()
                        }

                        HStack(alignment: .center, spacing: 16) {
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text("\(Int(route.safetyScore))")
                                    .font(.system(size: 44, weight: .black, design: .rounded))
                                    .foregroundColor(.green)
                                Text("%")
                                    .font(.system(size: 18, weight: .heavy))
                                    .foregroundColor(.green.opacity(0.7))
                            }
                            
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(route.reasons, id: \.self) { reason in
                                    Text("· \(reason)")
                                        .font(.system(size: 11))
                                        .foregroundColor(.white.opacity(0.8))
                                        .lineLimit(2)
                                }
                            }
                        }

                        Button {
                            showingNavigation = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "arrow.triangle.turn.up.right.circle.fill")
                                    .font(.title3)
                                Text("Start Navigation")
                                    .font(.headline).bold()
                            }
                            .foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 16)
                            .background(LinearGradient(colors: [.green, .teal], startPoint: .leading, endPoint: .trailing))
                            .cornerRadius(16)
                            .shadow(color: .green.opacity(0.45), radius: 10, y: 4)
                        }
                        .padding(.top, 4)
                    }
                    .padding(18)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(22)
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.green.opacity(0.3), lineWidth: 1.5))
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
                
                if !viewModel.routePOIs.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Label("Safety stops:", systemImage: "mappin.and.ellipse")
                                .font(.caption2).foregroundColor(.white.opacity(0.35))
                            ForEach(viewModel.routePOIs) { poi in
                                HStack(spacing: 4) {
                                    Image(systemName: poi.type.icon).font(.system(size: 9))
                                    Text(poi.name).font(.caption2)
                                }
                                .padding(.horizontal, 8).padding(.vertical, 5)
                                .background(poiColor(poi.type).opacity(0.15))
                                .foregroundColor(poiColor(poi.type))
                                .cornerRadius(8)
                            }
                        }
                        .padding(.horizontal, 18).padding(.bottom, 16)
                    }
                }
            }
        }
        .background(.ultraThinMaterial)
        .cornerRadius(24, corners: [.topLeft, .topRight])
        .overlay(
            RoundedCorner(radius: 24, corners: [.topLeft, .topRight])
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 20, y: -4)
    }

    private func zoomToRoute(_ route: SafetyRoute) {
        guard !route.coordinates.isEmpty else { return }
        var minLat = 90.0, maxLat = -90.0, minLon = 180.0, maxLon = -180.0
        for c in route.coordinates {
            minLat = min(minLat, c.latitude);  maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude); maxLon = max(maxLon, c.longitude)
        }
        let center = CLLocationCoordinate2D(latitude: (minLat+maxLat)/2, longitude: (minLon+maxLon)/2)
        let span   = MKCoordinateSpan(latitudeDelta: (maxLat-minLat)*1.6, longitudeDelta: (maxLon-minLon)*1.6)
        cameraPosition = .region(MKCoordinateRegion(center: center, span: span))
    }

    struct RouteArrow: Identifiable {
        let id = UUID()
        let coordinate: CLLocationCoordinate2D
        let bearing: Double  // degrees clockwise from north
    }

    struct RouteWaypoint: Identifiable {
        let id = UUID()
        let coordinate: CLLocationCoordinate2D
    }

    /// Sample arrow markers every ~3 segments along the route.
    private func routeArrows(for route: SafetyRoute) -> [RouteArrow] {
        let coords = route.coordinates
        guard coords.count >= 3 else { return [] }
        var arrows: [RouteArrow] = []
        let step = max(1, coords.count / 5)   // up to 5 arrows
        var i = step
        while i < coords.count - 1 {
            let from = coords[i - 1]
            let to   = coords[i]
            let bearing = bearingBetween(from: from, to: to)
            let mid = CLLocationCoordinate2D(
                latitude:  (from.latitude  + to.latitude)  / 2,
                longitude: (from.longitude + to.longitude) / 2
            )
            arrows.append(RouteArrow(coordinate: mid, bearing: bearing))
            i += step
        }
        return arrows
    }

    /// Intermediate waypoint dots (skip first and last which already have markers).
    private func routeWaypoints(for route: SafetyRoute) -> [RouteWaypoint] {
        let coords = route.coordinates
        guard coords.count > 4 else { return [] }
        let step = max(1, coords.count / 6)
        var wps: [RouteWaypoint] = []
        var i = step
        while i < coords.count - step {
            wps.append(RouteWaypoint(coordinate: coords[i]))
            i += step
        }
        return wps
    }

    /// Returns the coordinate closest to the midpoint of the route.
    private func routeMidpoint(for route: SafetyRoute) -> CLLocationCoordinate2D? {
        let coords = route.coordinates
        guard coords.count >= 2 else { return nil }
        return coords[coords.count / 2]
    }

    enum SafetyIconKind: CaseIterable {
        case police, cctv, hospital
        var sfSymbol: String {
            switch self {
            case .police:   return "shield.fill"
            case .cctv:     return "eye.fill"
            case .hospital: return "cross.fill"
            }
        }
        var color: Color {
            switch self {
            case .police:   return .blue
            case .cctv:     return .purple
            case .hospital: return .red
            }
        }
    }

    struct RouteSafetyIcon: Identifiable {
        let id = UUID()
        let coordinate: CLLocationCoordinate2D
        let kind: SafetyIconKind
    }

    /// Place police, CCTV, hospital icons evenly along the route, cycling through all three.
    private func routeSafetyIcons(for route: SafetyRoute) -> [RouteSafetyIcon] {
        let coords = route.coordinates
        guard coords.count >= 4 else { return [] }
        let kinds = SafetyIconKind.allCases
        let count = min(6, max(3, coords.count / 4))
        let step  = Double(coords.count - 1) / Double(count + 1)
        var icons: [RouteSafetyIcon] = []
        for i in 1...count {
            let idx   = min(coords.count - 1, Int((Double(i) * step).rounded()))
            let kind  = kinds[(i - 1) % kinds.count]
            icons.append(RouteSafetyIcon(coordinate: coords[idx], kind: kind))
        }
        return icons
    }

    /// Bearing in degrees (0 = North, 90 = East) between two coordinates.
    private func bearingBetween(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        let lat1 = from.latitude  * .pi / 180
        let lat2 = to.latitude    * .pi / 180
        let dLon = (to.longitude - from.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }

    private func poiColor(_ type: SafetyPOIType) -> Color {
        switch type {
        case .policeStation: return .blue
        case .hospital:      return .red
        case .fireStation:   return .orange
        case .cctv:          return .purple
        }
    }
}

extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat
    var corners: UIRectCorner
    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(roundedRect: rect, byRoundingCorners: corners,
                          cornerRadii: CGSize(width: radius, height: radius)).cgPath)
    }
}

struct SelectionRow: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    let color: Color
    let icon: String
    let isSelected: Bool
    let isFocused: Bool
    let onTap: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(color.opacity(0.15)).frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(color)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.4))
                    .kerning(0.5)
                
                TextField("", text: $text, prompt: 
                    Text(placeholder).foregroundColor(.white.opacity(0.3))
                )
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)
                .submitLabel(.search)
            }
            Spacer()
            
            if !text.isEmpty && isFocused {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.white.opacity(0.3))
                }
            }
        }
        .padding(10)
        .background(Color.white.opacity(isFocused ? 0.08 : (isSelected ? 0.05 : 0.02)))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(isFocused ? 0.2 : (isSelected ? 0.1 : 0.05)), lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture {
            onTap()
        }
    }
}

struct SelectionMarker: View {
    let color: Color
    let icon: String
    
    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.2))
                .frame(width: 44, height: 44)
            Circle()
                .fill(color)
                .frame(width: 28, height: 28)
                .shadow(color: color.opacity(0.5), radius: 8)
            Image(systemName: icon)
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.white)
        }
    }
}

struct RouteSafetyIconMarker: View {
    let kind: MapView.SafetyIconKind
    @State private var appear = false
    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                Circle()
                    .fill(kind.color.opacity(0.18))
                    .frame(width: 36, height: 36)
                Circle()
                    .fill(kind.color.opacity(0.9))
                    .frame(width: 26, height: 26)
                    .shadow(color: kind.color.opacity(0.6), radius: 5)
                Image(systemName: kind.sfSymbol)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
            }
            Text(kind == .police ? "Police" : kind == .cctv ? "CCTV" : "Hospital")
                .font(.system(size: 7, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 5).padding(.vertical, 2)
                .background(kind.color.opacity(0.75))
                .clipShape(Capsule())
        }
        .scaleEffect(appear ? 1 : 0.3)
        .opacity(appear ? 1 : 0)
        .animation(.spring(response: 0.5, dampingFraction: 0.65).delay(0.1), value: appear)
        .onAppear { appear = true }
    }
}

struct RouteArrowMarker: View {
    let bearing: Double
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.teal.opacity(0.18))
                .frame(width: 22, height: 22)
            Image(systemName: "chevron.up")
                .font(.system(size: 9, weight: .black))
                .foregroundColor(.mint)
                .rotationEffect(.degrees(bearing))
        }
    }
}

struct WaypointDot: View {
    @State private var pulse = false
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.teal.opacity(pulse ? 0.0 : 0.3))
                .frame(width: 16, height: 16)
                .scaleEffect(pulse ? 1.6 : 1.0)
                .animation(.easeOut(duration: 1.4).repeatForever(autoreverses: false), value: pulse)
            Circle()
                .fill(Color.white)
                .frame(width: 6, height: 6)
                .shadow(color: .teal, radius: 3)
        }
        .onAppear { pulse = true }
    }
}

struct RouteMidpointBadge: View {
    let route: SafetyRoute
    private var distKm: Double {
        let coords = route.coordinates
        guard coords.count >= 2 else { return 0 }
        var total = 0.0
        for i in 1..<coords.count {
            let a = CLLocation(latitude: coords[i-1].latitude, longitude: coords[i-1].longitude)
            let b = CLLocation(latitude: coords[i].latitude, longitude: coords[i].longitude)
            total += a.distance(from: b)
        }
        return total / 1000.0
    }
    private var walkMinutes: Int { max(1, Int(distKm / 5.0 * 60)) }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "figure.walk")
                .font(.system(size: 10, weight: .bold))
            VStack(alignment: .leading, spacing: 1) {
                Text(String(format: "%.1f km", distKm))
                    .font(.system(size: 10, weight: .black, design: .rounded))
                Text("~\(walkMinutes) min")
                    .font(.system(size: 8, weight: .medium))
                    .opacity(0.75)
            }
        }
        .foregroundColor(.white)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            Capsule().fill(Color.teal.opacity(0.85))
        )
        .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
        .shadow(color: .teal.opacity(0.5), radius: 6, y: 2)
    }
}

struct POIMarker: View {
    let poi: SafetyPOI
    @State private var showLabel = false
    var body: some View {
        VStack(spacing: 2) {
            if showLabel {
                Text(poi.name).font(.caption2).bold().foregroundColor(.white)
                    .padding(.horizontal, 7).padding(.vertical, 4)
                    .background(markerColor).cornerRadius(7)
                    .shadow(color: markerColor.opacity(0.5), radius: 4)
                    .transition(.scale.combined(with: .opacity))
            }
            ZStack {
                Circle().fill(markerColor.opacity(0.2)).frame(width: 34, height: 34)
                Circle().fill(markerColor).frame(width: 22, height: 22)
                    .shadow(color: markerColor.opacity(0.7), radius: 5)
                Image(systemName: poi.type.icon).font(.system(size: 10, weight: .bold)).foregroundColor(.white)
            }
            .onTapGesture { withAnimation(.spring()) { showLabel.toggle() } }
        }
    }
    private var markerColor: Color {
        switch poi.type {
        case .policeStation: return .blue
        case .hospital:      return .red
        case .fireStation:   return .orange
        case .cctv:          return .purple
        }
    }
}

struct OfflineMapGuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Get 100% Offline Maps").font(.title).bold()
                Text("SafeStep works offline. Download map tiles from Apple Maps for full visual support.")
                VStack(alignment: .leading, spacing: 10) {
                    GuideStep(number: 1, text: "Open Apple Maps app.")
                    GuideStep(number: 2, text: "Tap your profile icon.")
                    GuideStep(number: 3, text: "Select 'Offline Maps'.")
                    GuideStep(number: 4, text: "Download your city.")
                }
                .padding().background(.ultraThinMaterial).cornerRadius(12)
            }.padding()
        }.navigationTitle("Offline Fix")
    }
}

struct GuideStep: View {
    let number: Int
    let text: String
    var body: some View {
        HStack(alignment: .top) {
            Text("\(number).").bold().foregroundColor(.blue)
            Text(text)
        }
    }
}

struct LocationSuggestions: View {
    @Binding var text: String
    var isFocused: Bool
    let suggestions: [String]
    let onSelect: () -> Void
    
    var filtered: [String] {
        suggestions.filter { $0.lowercased().contains(text.lowercased()) && $0.lowercased() != text.lowercased() }
    }
    
    var body: some View {
        if isFocused && !filtered.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Divider().background(Color.white.opacity(0.1))
                ForEach(filtered.prefix(5), id: \.self) { suggestion in
                    Button {
                        withAnimation {
                            text = suggestion
                            onSelect()
                        }
                    } label: {
                        HStack {
                            Image(systemName: "location.fill")
                                .font(.caption).foregroundColor(.blue)
                            Text(suggestion)
                                .font(.system(size: 14)).foregroundColor(.white)
                            Spacer()
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                    }
                    Divider().background(Color.white.opacity(0.05))
                }
            }
            .transition(.opacity)
        }
    }
}
