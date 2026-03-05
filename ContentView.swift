import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = SafetyViewModel()
    @State private var selectedTab: Tab = .alerts
    @State private var showStartupPopup = true
    
    enum Tab {
        case map, alerts, profile
    }
    
    var body: some View {
        TabView(selection: $selectedTab) {

            EmergencyView(viewModel: viewModel)
                .tabItem {
                    Label("Alerts", systemImage: "exclamationmark.triangle.fill")
                }
                .tag(Tab.alerts)
            
            MapView(viewModel: viewModel)
                .tabItem {
                    Label("Map", systemImage: "map.fill")
                }
                .tag(Tab.map)
            
            ProfileView(viewModel: viewModel)
                .tabItem {
                    Label("Profile", systemImage: "person.crop.circle.fill")
                }
                .tag(Tab.profile)
        }
        .tint(.blue)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showStartupPopup) {
            WelcomeView(showMainApp: Binding(
                get: { !showStartupPopup },
                set: { if $0 { showStartupPopup = false } }
            ))
        }
    }
}
