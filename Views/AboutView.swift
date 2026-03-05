import SwiftUI

struct AboutView: View {
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HeaderSection()
                    
                    BenefitSection(
                        title: "1. Real-Time Safety Awareness",
                        description: "Instantly know where help is located with access to nearby police stations, hospitals, and safe public zones.",
                        icon: "shield.fill",
                        color: .blue
                    )
                    
                    BenefitSection(
                        title: "2. Safety-First Route Guidance",
                        description: "Choose a safer route based on emergency service coverage along your path, not just the shortest distance.",
                        icon: "map.fill",
                        color: .green
                    )
                    
                    BenefitSection(
                        title: "3. Emergency Assistance Mode",
                        description: "Reduces panic with a large SOS button, instant coordinate display, and visual/audio alert modes.",
                        icon: "exclamationmark.triangle.fill",
                        color: .red
                    )
                    
                    BenefitSection(
                        title: "4. Confidence & Mobility",
                        description: "Provides psychological safety and surroundings awareness for women, students, and vulnerable groups.",
                        icon: "figure.walk",
                        color: .orange
                    )
                    
                    BenefitSection(
                        title: "5. Fully Local & Private",
                        description: "No internet dependency and zero data tracking. Your location and safety data stay strictly on your device.",
                        icon: "lock.shield.fill",
                        color: .secondary
                    )
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Simple & Accessible")
                            .font(.headline)
                        Text("Clean Apple-style interface designed to be usable even under high stress.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top)
                    
                    Spacer(minLength: 40)
                }
                .padding()
            }
            .navigationTitle("About SafeStep")
        }
    }
}

struct HeaderSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "shield.lefthalf.filled")
                .resizable()
                .scaledToFit()
                .frame(width: 60, height: 60)
                .foregroundStyle(.red)
            
            Text("🆘 What SafeStep Provides")
                .font(.title)
                .bold()
            
            Text("SafeStep is more than a map; it's your companion for safety awareness, emergency support, and navigational confidence.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(.bottom)
    }
}

struct BenefitSection: View {
    let title: String
    let description: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                    .font(.headline)
                Text(title)
                    .font(.headline)
            }
            
            Text(description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(nil)
        }
    }
}
