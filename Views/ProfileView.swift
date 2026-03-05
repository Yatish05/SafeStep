import SwiftUI

struct ProfileView: View {
    @ObservedObject var viewModel: SafetyViewModel
    @State private var newContact = ""
    @State private var inputError: String? = nil
    @FocusState private var isContactFieldFocused: Bool
    @State private var appeared = false

    var body: some View {
        NavigationView {
            ZStack {
                Color.black
                .ignoresSafeArea()

                GeometryReader { geometry in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 24) {
                            headerSection
                                .padding(.top, 10)
                            
                            Spacer(minLength: 0)
                            
                            VStack(spacing: 32) {
                                quickActionsSection
                                
                                safetyChecklist
                                
                                emergencyContactsCard
                            }
                            
                            Spacer(minLength: 0)
                            
                            systemInfoSection
                                .padding(.bottom, 10)
                        }
                        .padding(.horizontal, 22)
                        .frame(width: geometry.size.width)
                        .frame(minHeight: geometry.size.height)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .onAppear { appeared = true }
            .navigationBarHidden(true)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isContactFieldFocused = false }
                        .bold()
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
    
    private var headerSection: some View {
        VStack(spacing: 4) {
            Text("SafeStep User")
                .font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundColor(.white)
        }
    }

    private var quickActionsSection: some View {
        NavigationLink(destination: SafetyGuideView()) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color.purple.opacity(0.15))
                        .frame(width: 48, height: 48)
                    Image(systemName: "shield.lefthalf.filled")
                        .foregroundColor(.purple)
                        .font(.system(size: 20, weight: .semibold))
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Safety Protocol")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                    Text("Review emergency instructions")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.4))
                }
                
                Spacer()
                
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.white.opacity(0.15))
            }
            .padding(18)
            .background(.ultraThinMaterial.opacity(0.8))
            .cornerRadius(32)
            .overlay(
                RoundedRectangle(cornerRadius: 32)
                    .stroke(LinearGradient(colors: [.white.opacity(0.15), .clear], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            )
        }
    }

    private var emergencyContactsCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label("Emergency Contacts", systemImage: "phone.circle.fill")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                Text("\(viewModel.emergencyContacts.count)/5")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.4))
            }

            if viewModel.emergencyContacts.isEmpty {
                Text("Add at least one contact so SOS alerts have a recipient.")
                    .font(.caption)
                    .foregroundColor(.orange.opacity(0.8))
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(viewModel.emergencyContacts.enumerated()), id: \.element) { index, contact in
                        ContactRow(
                            contact: contact,
                            isFirst: index == 0,
                            onCall: { callNumber(contact) },
                            onDelete: { deleteContact(contact) }
                        )
                    }
                }
            }

            HStack(spacing: 10) {
                Text("+91")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white.opacity(0.5))

                TextField("", text: $newContact)
                    .keyboardType(.numberPad)
                    .focused($isContactFieldFocused)
                    .font(.system(size: 15))
                    .foregroundColor(.white)
                    .placeholder(when: newContact.isEmpty) {
                        Text("Enter 10-digit number").foregroundColor(.white.opacity(0.2))
                    }
                    .onChange(of: newContact) { _, val in
                        let digits = val.filter(\.isNumber)
                        newContact = String(digits.prefix(10))
                        inputError = nil
                    }

                Button(action: addContact) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundColor(newContact.count == 10 ? .green : .white.opacity(0.2))
                }
                .disabled(newContact.count != 10)
            }
            .padding(14)
            .background(Color.white.opacity(0.05))
            .cornerRadius(28)
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(Color.white.opacity(0.1), lineWidth: 1))

            if let err = inputError {
                Text(err)
                    .font(.caption)
                    .foregroundColor(.red.opacity(0.8))
            }
            
            Text("🔒 Stored locally only. Never synced or shared.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.3))
        }
        .padding(24)
        .background(.ultraThinMaterial.opacity(0.8))
        .cornerRadius(40)
        .overlay(
            RoundedRectangle(cornerRadius: 40)
                .stroke(LinearGradient(colors: [.white.opacity(0.1), .clear], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        )
    }

    private var safetyChecklist: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            ChecklistItem(title: "Contacts", isDone: !viewModel.emergencyContacts.isEmpty)
            ChecklistItem(title: "Offline Maps", isDone: true)
            ChecklistItem(title: "SOS Audio", isDone: true)
            ChecklistItem(title: "Privacy Lock", isDone: true)
        }
    }

    private var systemInfoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                PrivacyBadge(text: "AES-256")
                PrivacyBadge(text: "Zero-Track")
                PrivacyBadge(text: "Offline")
            }
            .padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 2) {
                Text("App version")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.3))
                
                Text("1.0.0")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func addContact() {
        let digits = newContact.filter(\.isNumber)
        guard digits.count == 10 else {
            inputError = "Please enter exactly 10 digits."
            return
        }
        let full = "+91\(digits)"
        guard !viewModel.emergencyContacts.contains(full) else {
            inputError = "Number already saved."
            return
        }
        viewModel.emergencyContacts.append(full)
        newContact = ""
        inputError = nil
        isContactFieldFocused = false
    }

    private func deleteContact(_ contact: String) {
        viewModel.emergencyContacts.removeAll(where: { $0 == contact })
    }

    private func callNumber(_ number: String) {
        let cleaned = number.filter { $0.isNumber || $0 == "+" }
        guard let url = URL(string: "tel://\(cleaned)"),
              UIApplication.shared.canOpenURL(url) else { return }
        UIApplication.shared.open(url)
    }
}

struct ContactRow: View {
    let contact: String
    let isFirst: Bool
    let onCall: () -> Void
    let onDelete: () -> Void
    
    @State private var offset: CGFloat = 0
    private let kDeleteButtonWidth: CGFloat = 80
    private let kRowHeight: CGFloat = 52
    
    var body: some View {
        ZStack(alignment: .trailing) {
            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    offset = 0
                    onDelete()
                }
            }) {
                HStack {
                    Spacer()
                    VStack(spacing: 2) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 14))
                        Text("Delete")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(width: kDeleteButtonWidth)
                    .frame(height: kRowHeight)
                    .background(Color.red)
                }
            }
            .cornerRadius(26)
            
            HStack(spacing: 12) {
                Image(systemName: "phone.fill")
                    .foregroundColor(.green)
                    .font(.caption2)
                    .frame(width: 20)
                
                VStack(alignment: .leading, spacing: 0) {
                    Text(contact)
                        .foregroundColor(.white.opacity(0.9))
                        .font(.system(size: 14, weight: .bold))
                    
                    if isFirst {
                        Text("Primary Contact")
                            .font(.system(size: 8))
                            .foregroundColor(.blue.opacity(0.8))
                    }
                }
                
                Spacer()
                
                Button(action: onCall) {
                    Image(systemName: "phone.arrow.up.right")
                        .foregroundColor(.green)
                        .font(.system(size: 14, weight: .bold))
                }
                .padding(.trailing, 4)
            }
            .padding(.horizontal, 16)
            .frame(height: kRowHeight)
            .background(Color(red: 0.08, green: 0.08, blue: 0.08)) // Opaque background to hide delete button
            .cornerRadius(26)
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(Color.white.opacity(0.05), lineWidth: 1))
            .offset(x: offset)
            .gesture(
                DragGesture(minimumDistance: 10, coordinateSpace: .local)
                    .onChanged { value in
                        let translation = value.translation.width
                        if translation < 0 {
                            offset = max(translation, -kDeleteButtonWidth - 10)
                        } else if translation > 0 && offset < 0 {
                            offset = -kDeleteButtonWidth + translation
                        }
                    }
                    .onEnded { value in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            if value.translation.width < -kDeleteButtonWidth / 2 {
                                offset = -kDeleteButtonWidth
                            } else {
                                offset = 0
                            }
                        }
                    }
            )
        }
        .frame(height: kRowHeight)
    }
}

struct ChecklistItem: View {
    let title: String
    let isDone: Bool
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .foregroundColor(isDone ? .green : .white.opacity(0.2))
                .font(.system(size: 12, weight: .bold))
            
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(isDone ? .white : .white.opacity(0.4))
            
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.05))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isDone ? Color.green.opacity(0.2) : Color.white.opacity(0.05), lineWidth: 1)
        )
    }
}

struct PrivacyBadge: View {
    let text: String
    
    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .black))
            .foregroundColor(.white.opacity(0.4))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
    }
}

extension View {
    func placeholder<Content: View>(
        when shouldShow: Bool,
        alignment: Alignment = .leading,
        @ViewBuilder placeholder: () -> Content) -> some View {

        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}

struct SafetyGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    GuideSection(title: "SOS Basics", items: [
                        ("1.circle.fill", "Hold the SOS button", "A 3-second countdown will begin."),
                        ("2.circle.fill", "Auto-Evidence", "The app records video and takes photos."),
                        ("3.circle.fill", "SMS Alerts", "Your GPS link is sent to your contacts.")
                    ])
                }
                .padding(20)
            }
        }
        .navigationTitle("Safety Guide")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GuideSection: View {
    let title: String
    let items: [(String, String, String)]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.headline)
                .foregroundColor(.white)
            
            VStack(spacing: 12) {
                ForEach(0..<items.count, id: \.self) { i in
                    GuideRow(icon: items[i].0, title: items[i].1, subtitle: items[i].2)
                }
            }
        }
    }
}

struct GuideRow: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .font(.title3)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .bold()
                    .foregroundColor(.white)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.5))
            }
            Spacer()
        }
        .padding()
        .background(Color.white.opacity(0.05))
        .cornerRadius(20)
    }
}
