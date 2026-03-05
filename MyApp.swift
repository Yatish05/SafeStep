import SwiftUI

@main
struct MyApp: App {
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                if showSplash {
                    SplashScreenView(showSplash: $showSplash)
                        .transition(.opacity.combined(with: .scale(scale: 1.1)))
                } else {
                    ContentView()
                        .transition(.opacity)
                }
            }
            .preferredColorScheme(.dark)
            .animation(.easeInOut(duration: 0.6), value: showSplash)
        }
    }
}

struct SplashScreenView: View {
    @Binding var showSplash: Bool
    @State private var iconScale: CGFloat = 0.6
    @State private var iconOpacity: Double = 0.0
    @State private var textOpacity: Double = 0.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(0.15))
                        .frame(width: 140, height: 140)
                        .blur(radius: 10)
                    
                    Image(systemName: "shield.lefthalf.filled")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 75, height: 75)
                        .foregroundStyle(
                            LinearGradient(colors: [.red, .orange], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .shadow(color: .red.opacity(0.5), radius: 15)
                }
                .scaleEffect(iconScale)
                .opacity(iconOpacity)

                VStack(spacing: 4) {
                    Text("SafeStep")
                        .font(.system(size: 38, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .tracking(1.5)
                    
                    Text("Safety Intelligence")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.red.opacity(0.8))
                        .tracking(1)
                }
                .opacity(textOpacity)
                .offset(y: textOpacity == 0 ? 10 : 0)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.65)) {
                iconScale = 1.0
                iconOpacity = 1.0
            }
            
            withAnimation(.easeInOut(duration: 0.6).delay(0.3)) {
                textOpacity = 1.0
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                showSplash = false
            }
        }
    }
}
