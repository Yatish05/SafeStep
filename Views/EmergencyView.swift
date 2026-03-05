import SwiftUI
import CoreLocation
import AVFoundation
import MessageUI

struct EmergencyView: View {
    @ObservedObject var viewModel: SafetyViewModel
    @StateObject private var camera      = VideoRecorderManager()
    @StateObject private var sosManager  = SOSManager()   // GPS + SMS + haptics
    @State private var isEmergencyActive  = false
    
    enum ActiveAlert: Identifiable {
        case smsUnavailable
        var id: Int { hashValue }
    }
    @State private var activeAlert: ActiveAlert? = nil

    @State private var showSMSSheet       = false          // used by SOS countdown flow
    @State private var showShareSMSSheet  = false          // used by Share Live button
    @State private var pulseScale: CGFloat = 1.0
    @State private var ringOpacity: Double = 0.6
    @State private var glowRadius: CGFloat = 20
    @State private var countdownActive    = false
    @State private var countdown          = 3
    @State private var countdownTask: Task<Void, Never>? = nil
    @State private var vibrationTimer:    Timer? = nil
    @State private var contactCallIndex  = 0
    @State private var callCycleTask:    Task<Void, Never>? = nil
    @State private var activeContactName = ""
    @State private var nextCallCountdown  = 0
    @State private var smsDismissContinuation: CheckedContinuation<Void, Never>?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            RadialGradient(
                colors: [
                    (isEmergencyActive ? Color.red : Color.orange).opacity(isEmergencyActive ? 0.35 : 0.12),
                    .clear
                ],
                center: .center,
                startRadius: 0,
                endRadius: 420
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {

                    VStack(spacing: 6) {
                        HStack(spacing: 8) {
                            Image(systemName: isEmergencyActive ? "antenna.radiowaves.left.and.right" : "exclamationmark.shield.fill")
                                .font(.title2)
                                .foregroundColor(isEmergencyActive ? .red : .orange)
                                .symbolEffect(.bounce, value: isEmergencyActive)

                            Text(isEmergencyActive ? "EMERGENCY ACTIVE" : "Emergency Mode")
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        }

                        Text(isEmergencyActive
                             ? (nextCallCountdown > 0 ? "Next call to \(activeContactName) in \(nextCallCountdown)..." : "SOS Mode Active - Alerting Contacts")
                             : "Tap SOS only in a real emergency")
                            .font(.subheadline)
                            .foregroundColor(isEmergencyActive ? (nextCallCountdown > 0 ? .orange : .red) : .white.opacity(0.5))
                            .bold(isEmergencyActive)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 16)

                    ZStack {
                        ForEach(0..<3, id: \.self) { i in
                            Circle()
                                .stroke(
                                    (isEmergencyActive ? Color.red : Color.orange)
                                        .opacity(ringOpacity - Double(i) * 0.18),
                                    lineWidth: 1.5
                                )
                                .frame(
                                    width: 160 + CGFloat(i) * 44,
                                    height: 160 + CGFloat(i) * 44
                                )
                                .scaleEffect(pulseScale - CGFloat(i) * 0.04)
                        }

                        Button {
                            if isEmergencyActive {
                                stopEmergency()
                            } else if countdownActive {
                                cancelCountdown() // tap again to cancel
                            } else {
                                startCountdown()
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            colors: isEmergencyActive
                                                ? [.red, Color(red: 0.6, green: 0, blue: 0)]
                                                : (countdownActive
                                                    ? [.orange, Color(red: 0.7, green: 0.3, blue: 0)]
                                                    : [Color(red: 0.9, green: 0.2, blue: 0.1),
                                                       Color(red: 0.7, green: 0.05, blue: 0.05)]),
                                            center: .topLeading,
                                            startRadius: 10,
                                            endRadius: 120
                                        )
                                    )
                                    .frame(width: 148, height: 148)
                                    .shadow(color: (isEmergencyActive ? Color.red : Color.orange).opacity(0.7),
                                            radius: glowRadius)

                                VStack(spacing: 0) {
                                    if countdownActive {
                                        Text("\(countdown)")
                                            .font(.system(size: 68, weight: .black, design: .rounded))
                                            .foregroundColor(.white)
                                            .transition(.scale.combined(with: .opacity))
                                            .id(countdown)
                                        Text("Tap to cancel")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(.white.opacity(0.7))
                                    } else {
                                        Text(isEmergencyActive ? "STOP" : "SOS")
                                            .font(.system(size: 52, weight: .black, design: .rounded))
                                            .foregroundColor(.white)
                                    }
                                }
                            }
                        }
                        .buttonStyle(PlainButtonStyle())
                        .animation(.spring(response: 0.3), value: countdown)
                    }
                    .frame(height: 280)
                    .onAppear { startIdleAnimation() }

                    gpsStatusPill

                    if isEmergencyActive {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 10, height: 10)
                                .opacity(pulseScale > 1.05 ? 1 : 0.3)

                            Text(camera.isInterrupted ? "PAUSED — CALL" : "REC  \(camera.formattedTime)")
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(camera.isInterrupted ? .orange : .white)

                            Spacer()

                            HStack(spacing: 5) {
                                Image(systemName: "camera.fill").font(.caption)
                                Text("\(camera.photoCount) photos")
                                    .font(.caption).bold()
                            }
                            .foregroundColor(.white.opacity(0.8))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.black.opacity(0.4))
                            .cornerRadius(8)
                        }
                        .padding(.horizontal, 18).padding(.vertical, 10)
                        .background(.ultraThinMaterial)
                        .cornerRadius(14)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.red.opacity(0.4), lineWidth: 1))
                        .padding(.horizontal)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    HStack(spacing: 6) {
                        Circle()
                            .fill(isEmergencyActive ? .red : .green)
                            .frame(width: 8, height: 8)
                            .opacity(pulseScale > 1.05 ? 1 : 0.5)
                        Text(isEmergencyActive ? "ALERT SENT • BROADCASTING" : "STANDBY • READY")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(isEmergencyActive ? .red : .green)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background((isEmergencyActive ? Color.red : Color.green).opacity(0.12))
                    .cornerRadius(20)
                    .overlay(
                        Capsule().stroke((isEmergencyActive ? Color.red : Color.green).opacity(0.3), lineWidth: 1)
                    )

                    VStack(spacing: 8) {
                        HStack(spacing: 14) {
                            ActionButton(title: "Quick Call", icon: "phone.fill", color: .green) {
                                triggerQuickCall()
                            }
                            ActionButton(title: "Share Live", icon: "location.fill.viewfinder", color: .purple) {
                                shareLocation()
                            }
                        }
                        
                        HStack(spacing: 4) {
                            Image(systemName: "info.circle")
                            Text("Quick Call instantly dials your primary emergency contact.")
                        }
                        .font(.system(size: 11))
                        .foregroundColor(.green.opacity(0.8))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 4)
                    }
                    .padding(.horizontal)

                    Button {
                        if let url = URL(string: "App-prefs:MESSAGES") {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "message.fill")
                                .foregroundColor(.orange)
                                .font(.subheadline)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("SMS Setup")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                                Text("Turn off 'iMessage' in Settings to send SOS texts")
                                    .font(.system(size: 10))
                                    .foregroundColor(.white.opacity(0.5))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                                .foregroundColor(.orange.opacity(0.6))
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(Color.orange.opacity(0.08))
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.2), lineWidth: 1))
                    }
                    .padding(.horizontal)

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Indian Emergency Numbers", systemImage: "phone.badge.waveform.fill")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.4))
                            .padding(.horizontal)

                        let helplines: [(String, String, String, Color)] = [
                            ("112",  "112",  "National Emergency", .red),
                            ("100",  "100",  "Police",            .blue),
                            ("101",  "101",  "Fire Brigade",      .orange),
                            ("102",  "102",  "Ambulance",         .green),
                            ("1091", "1091", "Women's Helpline",  .purple),
                        ]

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(helplines, id: \.0) { deva, digits, label, color in
                                Button {
                                    if let url = URL(string: "tel://\(digits)") {
                                        UIApplication.shared.open(url)
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        ZStack {
                                            Circle().fill(color.opacity(0.18)).frame(width: 36, height: 36)
                                            Image(systemName: "phone.fill")
                                                .font(.caption).foregroundColor(color)
                                        }
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(deva)
                                                .font(.system(size: 18, weight: .black, design: .rounded))
                                                .foregroundColor(color)
                                            Text(label)
                                                .font(.system(size: 9, weight: .medium))
                                                .foregroundColor(.white.opacity(0.5))
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(color.opacity(0.08))
                                    .cornerRadius(12)
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.2), lineWidth: 1))
                                }
                            }
                        }
                        .padding(.horizontal)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Emergency Contacts", systemImage: "person.2.fill")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.4))
                            .padding(.horizontal)

                        VStack(spacing: 8) {
                            ForEach(viewModel.emergencyContacts.prefix(3), id: \.self) { contact in
                                HStack(spacing: 14) {
                                    ZStack {
                                        Circle().fill(Color.blue.opacity(0.15)).frame(width: 38, height: 38)
                                        Image(systemName: "person.fill")
                                            .foregroundColor(.blue).font(.subheadline)
                                    }
                                    Text(contact)
                                        .font(.subheadline)
                                        .foregroundColor(.white)
                                    Spacer()
                                    Button {
                                        let digits = contact.filter(\.isNumber)
                                        let number = digits.hasPrefix("91") ? digits : "91\(digits)"
                                        if let url = URL(string: "tel://\(number)") {
                                            UIApplication.shared.open(url)
                                        }
                                    } label: {
                                        Image(systemName: "phone.fill")
                                            .foregroundColor(.green)
                                            .font(.subheadline)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color.white.opacity(0.05))
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                )
                                .padding(.horizontal)
                            }
                        }
                    }

                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "simcard.2.fill")
                                .foregroundColor(.yellow)
                                .font(.subheadline)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Dual SIM? Avoid the picker")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                                Text("Settings → Phone → Default Voice Line")
                                    .font(.system(size: 10))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                                .foregroundColor(.yellow.opacity(0.6))
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(Color.yellow.opacity(0.08))
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.yellow.opacity(0.2), lineWidth: 1))
                    }
                    .padding(.horizontal)

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock.shield.fill")
                            .foregroundColor(.green.opacity(0.7))
                            .font(.subheadline)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Your GPS coordinates are used only to pre-fill SOS messages. No location data ever leaves your device except when you tap Send in the Messages app.")
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.4))
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(Color.green.opacity(0.06))
                    .cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.green.opacity(0.15), lineWidth: 1))
                    .padding(.horizontal)
                    .padding(.bottom, 32)
                }
            }
        }
        .onAppear {
        }
        .alert(item: $activeAlert) { alertType in
            switch alertType {
            case .smsUnavailable:
                return Alert(
                    title: Text("SMS Unavailable"),
                    message: Text("If the message cannot be sent, please check your cellular signal.\n\nIMPORTANT: For offline SOS texts to work reliably, you must turn off 'iMessage' in your iPhone Settings (Settings → Messages)."),
                    primaryButton: .default(Text("Use Quick Call")) {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            triggerQuickCall()
                        }
                    },
                    secondaryButton: .cancel(Text("OK"))
                )
            }
        }
        .sheet(isPresented: $showShareSMSSheet) {
            let recipients: [String] = {
                let saved = viewModel.emergencyContacts
                if saved.isEmpty { return ["112"] }
                return saved.map { c in
                    let digits = c.filter(\.isNumber)
                    return digits.hasPrefix("91") ? "+\(digits)" : "+91\(digits)"
                }
            }()
            MessageComposeView(
                recipients: recipients,
                body: buildShareSMSBody()
            )
            .ignoresSafeArea()
        }
        .overlay(alignment: .topTrailing) {
            if isEmergencyActive {
                VStack(spacing: 0) {
                    ZStack(alignment: .topLeading) {
                        CameraPreviewView(camera: camera)
                            .frame(width: 130, height: 175)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 7, height: 7)
                                .opacity(pulseScale > 1.05 ? 1 : 0.3)
                            Text(camera.formattedTime)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Capsule())
                        .padding(6)
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.red.opacity(0.7), lineWidth: 1.5)
                    )
                    .shadow(color: .red.opacity(0.4), radius: 10, y: 4)
                }
                .padding(.top, 56)
                .padding(.trailing, 16)
                .transition(.scale(scale: 0.7, anchor: .topTrailing).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: isEmergencyActive)
        .sheet(isPresented: $showSMSSheet, onDismiss: {
            smsDismissContinuation?.resume()
            smsDismissContinuation = nil
        }) {
            let recipients: [String] = {
                let saved = viewModel.emergencyContacts
                if saved.isEmpty { return ["112"] }
                return saved.map { c in
                    let digits = c.filter(\.isNumber)
                    return digits.hasPrefix("91") ? "+\(digits)" : "+91\(digits)"
                }
            }()
            MessageComposeView(
                recipients: recipients,
                body: sosManager.buildSMSBody()
            )
            .ignoresSafeArea()
        }
    }

    private var gpsStatusPill: some View {
        let status = sosManager.locationStatus
        let tint: Color = {
            switch status {
            case .available:                return .green
            case .fetching, .notDetermined: return .orange
            case .denied, .unavailable:     return .red
            }
        }()
        return HStack(spacing: 6) {
            Image(systemName: status.icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(tint)
            Text(status.label)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(tint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(tint.opacity(0.12))
        .cornerRadius(20)
        .overlay(Capsule().stroke(tint.opacity(0.3), lineWidth: 1))
    }

    private func startIdleAnimation() {
        withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
            pulseScale  = 1.12
            ringOpacity = 0.9
            glowRadius  = 36
        }
    }

    private func startCountdown() {
        countdown       = 3
        countdownActive = true

        camera.setup()

        sosManager.prepareHaptics()
        sosManager.triggerCountdownTick()
        let manager = self.sosManager
        vibrationTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { _ in
            Task { @MainActor in
                manager.triggerCountdownTick()
            }
        }

        countdownTask = Task {
            for tick in stride(from: 3, through: 1, by: -1) {
                if Task.isCancelled { return }
                await MainActor.run { countdown = tick }
                try? await Task.sleep(for: .seconds(1))
            }
            if !Task.isCancelled {
                await MainActor.run {
                    vibrationTimer?.invalidate()
                    vibrationTimer = nil
                    countdownActive = false
                    sosManager.triggerCountdownTick(intensity: 1.0)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        sosManager.triggerCountdownTick(intensity: 1.0)
                    }
                    startEmergency()
                }
            }
        }
    }

    private func cancelCountdown() {
        countdownTask?.cancel()
        countdownTask   = nil
        vibrationTimer?.invalidate()
        vibrationTimer  = nil
        countdownActive = false
        countdown       = 3
    }

    private func devanagari(_ n: Int) -> String {
        let map: [Character: Character] = [
            "0":"०","1":"१","2":"२","3":"३","4":"४",
            "5":"५","6":"६","7":"७","8":"८","9":"९"
        ]
        return String(String(n).map { map[$0] ?? $0 })
    }

    private func startEmergency() {
        isEmergencyActive  = true
        contactCallIndex   = 0
        AudioServicesPlaySystemSound(1005)
        viewModel.logEmergency()
        camera.startRecording()

        callCycleTask = Task {
            // Step 1: Open SMS to all emergency contacts (pre-filled, user taps Send once)
            await sendSOSSMS()
            
            // Wait for SMS sheet to fully dismiss
            try? await Task.sleep(for: .seconds(2))
            
            // WAIT for iOS to finish all transition animations and return SafeStep to the active screen
            while UIApplication.shared.applicationState != .active {
                if !isEmergencyActive || Task.isCancelled { return }
                try? await Task.sleep(for: .milliseconds(500))
            }
            // Add a small buffer to ensure the UI is fully responsive
            try? await Task.sleep(for: .milliseconds(800))

            // Step 2: After returning from Messages, cycle through calling each contact
            if isEmergencyActive, !Task.isCancelled {
                await callNextContact()
            }
        }
    }

    /// Presents an in-app SMS compose sheet and waits for it to be dismissed.
    /// Shows an alert when the device cannot send SMS (e.g. Wi-Fi-only iPad).
    @MainActor
    private func sendSOSSMS() async {
        guard MFMessageComposeViewController.canSendText() else {
            activeAlert = .smsUnavailable
            return
        }
        showSMSSheet = true
        await withCheckedContinuation { continuation in
            smsDismissContinuation = continuation
        }
    }

    /// Cycles through emergency contacts, calling each one in sequence.
    @MainActor
    private func callNextContact() async {
        guard isEmergencyActive else { return }

        let saved = viewModel.emergencyContacts
        let contacts: [(name: String, number: String)] = saved.isEmpty 
            ? [("Emergency Services", "112")] 
            : saved.map { c in
                let name   = c.components(separatedBy: "-").first?.trimmingCharacters(in: .whitespaces) ?? c
                let digits = c.filter(\.isNumber)
                let number = digits.hasPrefix("91") ? digits : "91\(digits)"
                return (name: name, number: number)
            }

        guard contactCallIndex < contacts.count else {
            activeContactName = ""
            return
        }

        let contact = contacts[contactCallIndex]
        activeContactName = contact.name

        // 1. Wait until app is actively showing on screen before triggering the prompt
        while UIApplication.shared.applicationState != .active {
            if !isEmergencyActive || Task.isCancelled { return }
            try? await Task.sleep(for: .milliseconds(500))
        }

        if let url = URL(string: "tel://\(contact.number)") {
            await UIApplication.shared.open(url)
        }

        // 3. Wait up to 3 seconds for iOS to ACTUALLY present the prompt (causing SafeStep to resign active)
        var didResignActive = false
        for _ in 0..<15 { // 15 * 0.2s = 3 seconds
            try? await Task.sleep(for: .milliseconds(200))
            if UIApplication.shared.applicationState != .active {
                didResignActive = true
                break
            }
        }

        // 4. If the call prompt successfully appeared, wait until the user returns
        if didResignActive {
            while UIApplication.shared.applicationState != .active {
                if !isEmergencyActive || Task.isCancelled { return }
                try? await Task.sleep(for: .milliseconds(200))
            }
            // Buffer after return
            try? await Task.sleep(for: .seconds(1))
        }

        guard isEmergencyActive, !Task.isCancelled else {
            activeContactName = ""
            nextCallCountdown = 0
            return
        }

        contactCallIndex += 1

        if contactCallIndex < contacts.count {
            let nextVal = contacts[contactCallIndex].name
            activeContactName = nextVal
            
            for i in stride(from: 5, through: 1, by: -1) {
                while UIApplication.shared.applicationState != .active {
                    if !isEmergencyActive || Task.isCancelled { return }
                    try? await Task.sleep(for: .milliseconds(200))
                }
                if !isEmergencyActive || Task.isCancelled { break }
                
                await MainActor.run { nextCallCountdown = i }
                try? await Task.sleep(for: .seconds(1))
            }
            
            await MainActor.run { 
                nextCallCountdown = 0 
                activeContactName = ""
            }
            
            // Wait to ensure we are STILL active before recursive call
            while UIApplication.shared.applicationState != .active {
                if !isEmergencyActive || Task.isCancelled { return }
                try? await Task.sleep(for: .milliseconds(200))
            }
            
            if isEmergencyActive && !Task.isCancelled {
                await callNextContact()
            }
        } else {
            activeContactName = ""
            nextCallCountdown = 0
        }
    }

    /// Stops the call cycle.
    private func stopCallCycle() {
        callCycleTask?.cancel()
        callCycleTask = nil
    }

    private func stopEmergency() {
        isEmergencyActive = false
        camera.stopRecording()
        stopCallCycle()
    }

    /// Triggers a direct phone call to the primary emergency contact or 112
    private func triggerQuickCall() {
        let contact = viewModel.emergencyContacts.first ?? "Emergency Services-112"
        let digits = contact.filter(\.isNumber)
        let number = digits.hasPrefix("91") ? digits : "91\(digits)"
        if let url = URL(string: "tel://\(number)"), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
    }

    private func updateCoordinates() { }

    private func shareLocation() {
        showShareSMSSheet = true
    }

    /// Builds the SMS body used specifically by the Share Live flow.
    private func buildShareSMSBody() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd MMM yyyy, hh:mm:ss a"
        let timestamp = formatter.string(from: Date())

        if let link = sosManager.appleMapsLink, let coord = sosManager.currentCoordinate {
            let lat = String(format: "%.6f", coord.latitude)
            let lon = String(format: "%.6f", coord.longitude)
            return """
            🚨 SafeStep Emergency Alert — I need immediate help!

            ⏰ \(timestamp)
            📍 \(link)
            GPS: \(lat), \(lon)

            Sent via SafeStep
            """
        } else {
            return """
            🚨 SafeStep Emergency Alert — I need immediate help!

            ⏰ \(timestamp)
            📍 Location unavailable — GPS acquiring signal

            Sent via SafeStep
            """
        }
    }

    private func presentShareSheet(items: [Any]) {
        let av = UIActivityViewController(activityItems: items, applicationActivities: nil)
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first?.rootViewController?
            .present(av, animated: true)
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.subheadline)
                Text(title).font(.subheadline).bold()
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(color.opacity(0.85))
            .cornerRadius(14)
            .shadow(color: color.opacity(0.35), radius: 8, y: 3)
        }
    }
}

struct MessageComposeView: UIViewControllerRepresentable {
    let recipients: [String]
    let body: String
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = recipients
        vc.body = body
        vc.messageComposeDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: MFMessageComposeViewController, context: Context) {}

    class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let parent: MessageComposeView
        init(_ parent: MessageComposeView) { self.parent = parent }

        func messageComposeViewController(_ controller: MFMessageComposeViewController,
                                          didFinishWith result: MessageComposeResult) {
            let view = self.parent
            Task { @MainActor in
                view.dismiss()
            }
        }
    }
}
