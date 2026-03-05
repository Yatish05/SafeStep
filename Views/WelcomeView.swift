import SwiftUI

struct OnboardingPage {
    let icon: String
    let iconColors: [Color]
    let title: String
    let subtitle: String
    let description: String
    let accentColor: Color
}

struct WelcomeView: View {
    @Binding var showMainApp: Bool
    @State private var currentPage = 0
    @State private var animateLogo = false
    @State private var animatePulse = false

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "figure.walk.circle.fill",
            iconColors: [.blue, .cyan],
            title: "Welcome to SafeStep",
            subtitle: "Chandigarh's Safety Intelligence",
            description: "Navigate Chandigarh with confidence.\nSafeStep follows a natively local architecture for your safety.",
            accentColor: .blue
        ),
        OnboardingPage(
            icon: "shield.lefthalf.filled",
            iconColors: [.green, .mint],
            title: "Intelligent Route Safety",
            subtitle: "Know Your Safest Path",
            description: "Every search pinpoints the single safest route available, prioritizing your security above all else.",
            accentColor: .green
        ),
        OnboardingPage(
            icon: "location.magnifyingglass",
            iconColors: [.purple, .indigo],
            title: "Precision Landmark Search",
            subtitle: "Hospitals · Emergency · Police",
            description: "Built-in precise coordinates for key Chandigarh landmarks. Find help exactly where it counts, natively local.",
            accentColor: .purple
        ),
        OnboardingPage(
            icon: "exclamationmark.triangle.fill",
            iconColors: [.orange, .red],
            title: "Emergency SOS Ready",
            subtitle: "Offline SMS Alert & Photos",
            description: "Upon activation, SafeStep will record video, capture photos, call contacts, and send an offline SMS alert.",
            accentColor: .orange
        )
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            RadialGradient(
                colors: [pages[currentPage].accentColor.opacity(0.25), .clear],
                center: .top,
                startRadius: 0,
                endRadius: 500
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.6), value: currentPage)

            VStack(spacing: 0) {
                TabView(selection: $currentPage) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                        OnboardingPageView(page: page, isActive: currentPage == index)
                            .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                .animation(.easeInOut(duration: 0.4), value: currentPage)

                VStack(spacing: 24) {
                    HStack(spacing: 8) {
                        ForEach(0..<pages.count, id: \.self) { i in
                            Capsule()
                                .fill(i == currentPage ? pages[currentPage].accentColor : Color.white.opacity(0.2))
                                .frame(width: i == currentPage ? 24 : 8, height: 8)
                                .animation(.spring(response: 0.4, dampingFraction: 0.7), value: currentPage)
                        }
                    }

                    Button(action: handleCTA) {
                        HStack(spacing: 10) {
                            Text(currentPage == pages.count - 1 ? "Start Safe Journey" : "Continue")
                                .font(.headline)
                                .bold()
                            Image(systemName: currentPage == pages.count - 1 ? "arrow.up.right.circle.fill" : "arrow.right.circle.fill")
                                .font(.title3)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(
                            LinearGradient(
                                colors: [pages[currentPage].accentColor, pages[currentPage].accentColor.opacity(0.7)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(20)
                        .shadow(color: pages[currentPage].accentColor.opacity(0.4), radius: 16, y: 6)
                    }
                    .animation(.easeInOut(duration: 0.3), value: currentPage)

                    if currentPage < pages.count - 1 {
                        Button("Skip to App") {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                                showMainApp = true
                            }
                        }
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.4))
                    } else {
                        Spacer().frame(height: 20)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 36)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func handleCTA() {
        if currentPage < pages.count - 1 {
            withAnimation(.easeInOut(duration: 0.4)) {
                currentPage += 1
            }
        } else {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                showMainApp = true
            }
        }
    }
}

struct OnboardingPageView: View {
    let page: OnboardingPage
    let isActive: Bool

    @State private var appear = false
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 36) {
            Spacer()

            ZStack {
                Circle()
                    .stroke(page.accentColor.opacity(0.15), lineWidth: 1)
                    .frame(width: pulse ? 200 : 180, height: pulse ? 200 : 180)
                    .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: pulse)

                Circle()
                    .stroke(page.accentColor.opacity(0.25), lineWidth: 1.5)
                    .frame(width: 150, height: 150)

                Circle()
                    .fill(page.accentColor.opacity(0.12))
                    .frame(width: 120, height: 120)
                    .blur(radius: 6)

                Image(systemName: page.icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 72, height: 72)
                    .foregroundStyle(
                        LinearGradient(colors: page.iconColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .shadow(color: page.accentColor.opacity(0.6), radius: 20)
            }
            .scaleEffect(appear ? 1.0 : 0.6)
            .opacity(appear ? 1.0 : 0)

            VStack(spacing: 14) {
                Text(page.title)
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text(page.subtitle)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(page.accentColor)
                    .multilineTextAlignment(.center)

                Text(page.description)
                    .font(.body)
                    .foregroundColor(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
            }
            .offset(y: appear ? 0 : 30)
            .opacity(appear ? 1.0 : 0)

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.75).delay(0.1)) {
                appear = true
            }
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true).delay(0.5)) {
                pulse = true
            }
        }
        .onDisappear {
            appear = false
            pulse = false
        }
    }
}

struct FeatureCard: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.blue)
                .frame(width: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .bold()
                    .foregroundColor(.white)
                Text(description)
                    .font(.caption)
                    .foregroundColor(.gray)
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding()
        .background(Color.white.opacity(0.05))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.1), lineWidth: 1))
    }
}
