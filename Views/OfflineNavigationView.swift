import SwiftUI
import CoreLocation

struct OfflineNavigationView: View {
    let route: SafetyRoute
    let source: String
    let destination: String
    @Environment(\.dismiss) private var dismiss
    @State private var currentStep: Int = 0

    // Generate human-readable turn instructions from step names
    private var instructions: [NavStep] {
        let steps = route.steps
        guard steps.count > 1 else { return [] }
        var result: [NavStep] = []

        result.append(NavStep(
            icon: "location.circle.fill",
            color: .blue,
            instruction: "Start at \(steps[0])",
            detail: "Your starting point"
        ))

        for i in 1..<steps.count - 1 {
            let bearing = self.bearing(from: route.coordinates[i - 1],
                                       to: route.coordinates[i])
            let nextBearing = self.bearing(from: route.coordinates[i],
                                           to: route.coordinates[i + 1])
            let turn = turnDescription(from: bearing, to: nextBearing)
            result.append(NavStep(
                icon: turnIcon(from: bearing, to: nextBearing),
                color: .white,
                instruction: "\(turn) onto \(steps[i])",
                detail: distanceLabel(
                    from: route.coordinates[i],
                    to: route.coordinates[min(i + 1, route.coordinates.count - 1)])
            ))
        }

        result.append(NavStep(
            icon: "mappin.circle.fill",
            color: .green,
            instruction: "Arrive at \(steps[steps.count - 1])",
            detail: "You have reached your destination"
        ))

        return result
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                VStack(spacing: 4) {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.white.opacity(0.5))
                        }
                        Spacer()
                        VStack(spacing: 2) {
                            Text("LOCAL NAVIGATION")
                                .font(.system(size: 10, weight: .black))
                                .kerning(1)
                                .foregroundColor(.green.opacity(0.8))
                            Text("\(source)  →  \(destination)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        Spacer()
                        VStack(spacing: 1) {
                            Text("\(Int(route.safetyScore))%")
                                .font(.system(size: 15, weight: .black))
                                .foregroundColor(.green)
                            Text("SAFE")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(.green.opacity(0.7))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.1))
                            Capsule()
                                .fill(LinearGradient(
                                    colors: [.green, .teal],
                                    startPoint: .leading, endPoint: .trailing))
                                .frame(width: instructions.isEmpty ? 0 :
                                       geo.size.width * CGFloat(currentStep + 1) /
                                       CGFloat(instructions.count))
                                .animation(.spring(), value: currentStep)
                        }
                    }
                    .frame(height: 3)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 6)
                }
                .background(Color.white.opacity(0.05))

                if !instructions.isEmpty {
                    let step = instructions[currentStep]
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(step.color.opacity(0.15))
                                .frame(width: 52, height: 52)
                            Image(systemName: step.icon)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(step.color)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.instruction)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                            Text(step.detail)
                                .font(.system(size: 12))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        Spacer()
                        Text("\(currentStep + 1)/\(instructions.count)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white.opacity(0.3))
                    }
                    .padding(18)
                    .background(
                        LinearGradient(
                            colors: [step.color.opacity(0.12), Color.clear],
                            startPoint: .leading, endPoint: .trailing)
                    )
                    .overlay(
                        Rectangle().fill(step.color).frame(width: 3),
                        alignment: .leading
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .animation(.easeInOut(duration: 0.25), value: currentStep)
                }

                Divider().background(Color.white.opacity(0.06)).padding(.vertical, 10)

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(Array(instructions.enumerated()), id: \.offset) { idx, step in
                                HStack(spacing: 14) {
                                    ZStack {
                                        Circle()
                                            .fill(idx == currentStep ?
                                                  step.color.opacity(0.2) :
                                                  Color.white.opacity(0.05))
                                            .frame(width: 36, height: 36)
                                        Image(systemName: step.icon)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(
                                                idx == currentStep ? step.color :
                                                idx < currentStep ? .green.opacity(0.5) :
                                                .white.opacity(0.25))
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(step.instruction)
                                            .font(.system(size: 13,
                                                          weight: idx == currentStep ? .bold : .regular))
                                            .foregroundColor(
                                                idx == currentStep ? .white :
                                                idx < currentStep ? .white.opacity(0.35) :
                                                .white.opacity(0.6))
                                        if idx == currentStep || idx > currentStep {
                                            Text(step.detail)
                                                .font(.system(size: 11))
                                                .foregroundColor(.white.opacity(0.3))
                                        }
                                    }
                                    Spacer()

                                    if idx < currentStep {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.green.opacity(0.6))
                                            .font(.system(size: 14))
                                    }
                                }
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(
                                    idx == currentStep ?
                                    Color.green.opacity(0.06) :
                                    Color.clear
                                )
                                .cornerRadius(12)
                                .id(idx)
                                .onTapGesture {
                                    withAnimation { currentStep = idx }
                                }
                            }
                        }
                        .padding(.horizontal, 2)
                        .padding(.bottom, 100)
                    }
                    .onChange(of: currentStep) { _, newStep in
                        withAnimation {
                            proxy.scrollTo(newStep, anchor: .center)
                        }
                    }
                }

                Spacer(minLength: 0)
            }

            VStack {
                Spacer()
                HStack(spacing: 16) {
                    Button {
                        withAnimation { if currentStep > 0 { currentStep -= 1 } }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.left")
                            Text("Previous")
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(currentStep == 0 ? .white.opacity(0.2) : .white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white.opacity(currentStep == 0 ? 0.04 : 0.1))
                        .cornerRadius(16)
                    }
                    .disabled(currentStep == 0)

                    Button {
                        withAnimation {
                            if currentStep < instructions.count - 1 {
                                currentStep += 1
                            } else {
                                dismiss()
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(currentStep < instructions.count - 1 ? "Next Step" : "Done")
                            Image(systemName: currentStep < instructions.count - 1
                                  ? "chevron.right" : "checkmark")
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            LinearGradient(colors: [.green, .teal],
                                           startPoint: .leading, endPoint: .trailing))
                        .cornerRadius(16)
                        .shadow(color: .green.opacity(0.4), radius: 10, y: 4)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .background(
                    LinearGradient(
                        colors: [Color.black, Color.black.opacity(0)],
                        startPoint: .bottom, endPoint: .top)
                    .ignoresSafeArea()
                )
            }
        }
    }

    private func bearing(from: CLLocationCoordinate2D,
                         to: CLLocationCoordinate2D) -> Double {
        let lat1 = from.latitude * .pi / 180
        let lat2 = to.latitude  * .pi / 180
        let dLon = (to.longitude - from.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return atan2(y, x) * 180 / .pi
    }

    private func turnDescription(from b1: Double, to b2: Double) -> String {
        var diff = b2 - b1
        while diff > 180  { diff -= 360 }
        while diff < -180 { diff += 360 }
        if diff > 45  { return "Turn right" }
        if diff < -45 { return "Turn left"  }
        return "Continue straight"
    }

    private func turnIcon(from b1: Double, to b2: Double) -> String {
        var diff = b2 - b1
        while diff > 180  { diff -= 360 }
        while diff < -180 { diff += 360 }
        if diff > 45  { return "arrow.turn.up.right" }
        if diff < -45 { return "arrow.turn.up.left"  }
        return "arrow.up"
    }

    private func distanceLabel(from c1: CLLocationCoordinate2D,
                                to c2: CLLocationCoordinate2D) -> String {
        let loc1 = CLLocation(latitude: c1.latitude, longitude: c1.longitude)
        let loc2 = CLLocation(latitude: c2.latitude, longitude: c2.longitude)
        let metres = loc1.distance(from: loc2)
        if metres < 1000 {
            return String(format: "%.0f m ahead", metres)
        } else {
            return String(format: "%.1f km ahead", metres / 1000)
        }
    }
}

struct NavStep {
    let icon: String
    let color: Color
    let instruction: String
    let detail: String
}
