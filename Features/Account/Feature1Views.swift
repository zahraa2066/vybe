import Combine
import SwiftUI
import PhotosUI
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore



// Feature 1 demo: account, profile, settings, session, and notifications.
// This project uses local demo storage; Firebase is intentionally not configured.
struct VYBEEmptyState: View {
    let title: String
    let systemImage: String
    let detail: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage).font(.largeTitle).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }
}
enum AccountRole: String, CaseIterable, Codable, Identifiable {
    case member = "Member", coach = "Coach", advisor = "Advisor"
    var id: String { rawValue }
}
enum AccountFitnessLevel: String, CaseIterable, Codable, Identifiable {
    case beginner = "Beginner", intermediate = "Intermediate", advanced = "Advanced"
    var id: String { rawValue }
}
enum ProfilePrivacy: String, CaseIterable, Codable, Identifiable {
    case members = "Members only", friends = "Friends only"
    var id: String { rawValue }
}
struct MemberProfile: Codable {
    var name = "Alex Morgan"
    var email = "alex.morgan@example.com"
    var username = "alexm"
    var bio = "Building better habits, one day at a time."
    var fitnessLevel: AccountFitnessLevel = .beginner
    var privacy: ProfilePrivacy = .members
}
struct NotificationPreferences: Codable {
    var workouts = true
    var challenges = true
    var community = true
    var wellness = false
}
struct VYBENotification: Identifiable, Codable {
    var id = UUID()
    var title: String
    var detail: String
    var date: Date
    var isRead = false
}

@MainActor
final class AccountStore: ObservableObject {
    @Published var signedIn: Bool {
        didSet { defaults.set(signedIn, forKey: "vybe.demo.signedIn") }
    }
    @Published var profile: MemberProfile {
        didSet { save(profile, key: "vybe.demo.profile") }
    }
    @Published var notifications: [VYBENotification] {
        didSet { save(notifications, key: "vybe.demo.notifications") }
    }
    @Published var preferences: NotificationPreferences {
        didSet { save(preferences, key: "vybe.demo.preferences") }
    }
    @Published var requestedRole: AccountRole? {
        didSet {
            if let requestedRole { defaults.set(requestedRole.rawValue, forKey: "vybe.demo.requestedRole") }
            else { defaults.removeObject(forKey: "vybe.demo.requestedRole") }
        }
    }
    private let defaults = UserDefaults.standard
    let roleRequests = RoleRequestStorage.make()
    @Published var activeRole: AccountRole = .member
    @Published var isAdmin = false
    @Published var requestStatus: RequestStatus = .pending
    @Published var requestError: String?
    // True until a new Coach/Advisor request has been stored.
    private var needsSubmit: Bool {
        get { defaults.bool(forKey: "vybe.demo.needsSubmit") }
        set { defaults.set(newValue, forKey: "vybe.demo.needsSubmit") }
    }

    func syncRoleRequest() async {
        let email = profile.email
        do {
            var item = try await roleRequests.request(id: RoleRequest.id(for: email))
            if let role = requestedRole, needsSubmit || item == nil {
                let new = RoleRequest(id: RoleRequest.id(for: email), name: profile.name, email: email, role: role)
                try await roleRequests.save(new)
                needsSubmit = false
                item = new
            }
            guard email == profile.email else { return }
            requestError = nil
            requestStatus = item?.status ?? .pending
            if let item { requestedRole = item.status == .approved ? nil : item.role; activeRole = item.status == .approved ? item.role : .member }
        } catch { requestError = "Couldn't reach request storage: \(error.localizedDescription)" }
    }

    func continueAsMember() {
        let id = RoleRequest.id(for: profile.email)
        requestedRole = nil
        Task { try? await roleRequests.delete(id: id) }
    }

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: "vybe.demo.profile"), let value = try? JSONDecoder().decode(MemberProfile.self, from: data) { profile = value }
        else { profile = MemberProfile() }
        if let data = defaults.data(forKey: "vybe.demo.notifications"), let value = try? JSONDecoder().decode([VYBENotification].self, from: data) { notifications = value }
        else {
            let now = Date()
            notifications = [
                VYBENotification(title: "Challenge starts tomorrow", detail: "7-Day Step Challenge · 12 friends participating", date: now.addingTimeInterval(-600)),
                VYBENotification(title: "Sam commented on your post", detail: "Great work — keep it up!", date: now.addingTimeInterval(-3600)),
                VYBENotification(title: "Your 3-Day Streak badge", detail: "Keep your momentum going", date: now.addingTimeInterval(-86400 * 2), isRead: true)
            ]
        }
        if let data = defaults.data(forKey: "vybe.demo.preferences"), let value = try? JSONDecoder().decode(NotificationPreferences.self, from: data) { preferences = value }
        else { preferences = NotificationPreferences() }
        signedIn = false
        requestedRole = nil
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
    private func validEmail(_ email: String) -> Bool {
        let parts = email.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "@")
        return parts.count == 2 && parts[1].contains(".")
    }
    private func validPassword(_ value: String) -> Bool {
        value.count >= 8 && value.contains(where: \.isLetter) && value.contains(where: \.isNumber)
    }
    private func ensureDirectoryProfile() async throws {
        let ref = Firestore.firestore().collection("users").document(profile.email)
        let snapshot = try await ref.getDocument()
        if !snapshot.exists {
            let member = Member(id: profile.email, name: profile.name, role: "Member")
            try await ref.setData(Firestore.Encoder().encode(member))
        }
    }
    func register(name: String, email: String, password: String, confirmation: String, role: AccountRole) async -> String? {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, validEmail(email) else { return "Enter your name and a valid email address." }
        guard validPassword(password) else { return "Use at least 8 characters, including a letter and a number." }
        guard password == confirmation else { return "The passwords do not match." }
        do { _ = try await Auth.auth().createUser(withEmail: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password) } catch { return error.localizedDescription }
        if let change = Auth.auth().currentUser?.createProfileChangeRequest() {
            change.displayName = cleanName
            try? await change.commitChanges()
        }
        profile = MemberProfile()
        notifications = []
        activeRole = .member
        profile.name = cleanName
        profile.email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        profile.username = String(cleanName.lowercased().filter { $0.isLetter || $0.isNumber }.prefix(18))
        requestedRole = role == .member ? nil : role
        needsSubmit = role != .member
        requestStatus = .pending
        do { try await ensureDirectoryProfile() } catch { try? Auth.auth().signOut(); return "Account created, but profile setup failed. Log in to retry: \(error.localizedDescription)" }
        if role != .member { await syncRoleRequest() }
        signedIn = true
        return nil
    }
    func signIn(email: String, password: String) async -> String? {
        guard validEmail(email), !password.isEmpty else { return "Enter a valid email and password." }
        let newEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        do {
            let result = try await Auth.auth().signIn(withEmail: newEmail, password: password)
            if profile.email != newEmail { profile = MemberProfile(); notifications = []; preferences = NotificationPreferences() }
            profile.email = newEmail
            profile.name = result.user.displayName ?? String(newEmail.split(separator: "@").first ?? "Member").capitalized
            requestedRole = nil; needsSubmit = false; requestStatus = .pending; activeRole = .member
            isAdmin = result.user.uid == "YVwDqOWlm2VyA1Hz8aE6sDw0dot2"
            if !isAdmin { try await ensureDirectoryProfile(); await syncRoleRequest() }
            signedIn = true
            return nil
        } catch { return error.localizedDescription }
    }
    func resetPassword(email: String) async -> String {
        do { try await Auth.auth().sendPasswordReset(withEmail: email); return "Password reset email sent." }
        catch { return error.localizedDescription }
    }
    func updateProfile(name: String, username: String, bio: String, level: AccountFitnessLevel, privacy: ProfilePrivacy) -> String? {
        let cleanUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let validUsername = cleanUsername.range(of: "^[A-Za-z0-9_]{3,20}$", options: .regularExpression) != nil
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, validUsername else {
            return "Enter a name and a username of 3–20 letters, numbers, or underscores."
        }
        profile.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.username = cleanUsername
        profile.bio = bio
        profile.fitnessLevel = level
        profile.privacy = privacy
        return nil
    }
    func markRead(_ id: UUID) {
        guard let index = notifications.firstIndex(where: { $0.id == id }) else { return }
        notifications[index].isRead = true
    }
    func deleteNotification(_ id: UUID) { notifications.removeAll { $0.id == id } }
    func logOut() { try? Auth.auth().signOut(); signedIn = false; isAdmin = false; activeRole = .member; requestedRole = nil }
    func deleteAccount() async -> String? {
        guard let user = Auth.auth().currentUser else { return "Sign in again first." }
        do { try await user.delete(); logOut(); profile = MemberProfile(); notifications = []; preferences = NotificationPreferences(); return nil }
        catch { return error.localizedDescription }
    }
    var unreadCount: Int { notifications.filter { !$0.isRead }.count }
}

struct AccountRootView: View {
    @EnvironmentObject private var store: AccountStore
    var body: some View {
        Group {
            if !store.signedIn { AuthFlowView() }
            else if store.isAdmin { NavigationStack { AdminDashboardView().toolbar { Button("Log Out") { store.logOut() } } } }
            else if let role = store.requestedRole { PendingRoleView(role: role) }
            else { AccountTabsView().modifier(ModerationStatus()) }
        }
        .tint(Color(red: 0.17, green: 0.48, blue: 0.43))
    }
}

struct AuthFlowView: View {
    enum Page { case welcome, signIn, signUp }
    @State private var page: Page = .welcome
    var body: some View {
        NavigationStack {
            Group {
                switch page {
                case .welcome: WelcomeScreen(onStart: { page = .signUp }, onLogin: { page = .signIn })
                case .signIn: SignInScreen(onSignUp: { page = .signUp })
                case .signUp: SignUpScreen(onLogin: { page = .signIn })
                }
            }
            .toolbar {
                if page != .welcome { ToolbarItem(placement: .topBarLeading) { Button("Back") { page = .welcome } } }
            }
        }
    }
}
struct BrandMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26).fill(Color(red: 0.17, green: 0.48, blue: 0.43)).frame(width: 84, height: 84)
            Image(systemName: "figure.run").font(.system(size: 42, weight: .bold)).foregroundStyle(.white)
        }
        .accessibilityLabel("VYBE fitness mark")
    }
}
struct WelcomeScreen: View {
    let onStart: () -> Void
    let onLogin: () -> Void
    @State private var showAdmin = false
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            BrandMark()
            Text("VYBE").font(.system(size: 38, weight: .bold, design: .rounded))
            Text("Move better. Feel better.").font(.title3).foregroundStyle(.secondary)
            Text("Your wellness journey starts here.").multilineTextAlignment(.center).foregroundStyle(.secondary)
            Spacer()
            Button("Get Started", action: onStart).buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
            Button("Already have an account? Log In", action: onLogin).buttonStyle(.plain)
            Button("Admin access", action: onLogin).font(.footnote)
        }
        .padding(28)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAdmin) { AdminGateView() }
    }
}
struct SignInScreen: View {
    @EnvironmentObject private var store: AccountStore
    let onSignUp: () -> Void
    @State private var email = ""
    @State private var password = ""
    @State private var message = ""
    @State private var showAlert = false
    @State private var showReset = false
    var body: some View {
        Form {
            Section {
                Text("Welcome back").font(.largeTitle.bold())
                Text("Log in to continue your journey.").foregroundStyle(.secondary)
                TextField("Email address", text: $email).textInputAutocapitalization(.never).keyboardType(.emailAddress).textContentType(.emailAddress)
                SecureField("Password", text: $password).textContentType(.password)
                Button("Forgot password?") { Task { message = await store.resetPassword(email: email); showAlert = true } }.frame(maxWidth: .infinity, alignment: .trailing)
                Button("Log In") {
                    Task { if let error = await store.signIn(email: email, password: password) { message = error; showAlert = true } }
                }.buttonStyle(.borderedProminent).frame(maxWidth: .infinity)
            }
            Section { Button("Don't have an account? Sign Up", action: onSignUp).frame(maxWidth: .infinity) }
            
        }
        .navigationTitle("Log In")
        .alert("VYBE", isPresented: $showAlert) { Button("OK", role: .cancel) {} } message: { Text(message) }
        .alert("Password reset", isPresented: $showReset) { Button("OK", role: .cancel) {} } message: { Text("If this email is registered, a reset link would be sent. Connect Firebase Auth to enable this.") }
    }
}
struct SignUpScreen: View {
    @EnvironmentObject private var store: AccountStore
    let onLogin: () -> Void
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var role: AccountRole = .member
    @State private var message = ""
    @State private var showAlert = false
    var body: some View {
        Form {
            Section {
                Text("Join the VYBE community.").foregroundStyle(.secondary)
                TextField("Full name", text: $name).textContentType(.name)
                TextField("Email address", text: $email).textInputAutocapitalization(.never).keyboardType(.emailAddress).textContentType(.emailAddress)
                SecureField("Password", text: $password).textContentType(.newPassword)
                SecureField("Confirm password", text: $confirmation)
                Picker("Choose your role", selection: $role) { ForEach(AccountRole.allCases) { Text($0.rawValue).tag($0) } }
                Text("Coach and Advisor accounts require admin approval.").font(.footnote).foregroundStyle(.secondary)
                Button("Create Account") {
                    Task { if let error = await store.register(name: name, email: email, password: password, confirmation: confirmation, role: role) { message = error; showAlert = true } }
                }.buttonStyle(.borderedProminent).frame(maxWidth: .infinity)
            }
            Section { Button("Already have an account? Log In", action: onLogin).frame(maxWidth: .infinity) }
            
        }
        .navigationTitle("Create Account")
        .alert("Check your details", isPresented: $showAlert) { Button("OK", role: .cancel) {} } message: { Text(message) }
    }
}
struct PendingRoleView: View {
    @EnvironmentObject private var store: AccountStore
    let role: AccountRole
    @State private var showProfile = false
    var body: some View {
        VStack(spacing: 18) {
            BrandMark()
            Text(store.requestStatus == .declined ? "Request declined" : "Waiting for approval").font(.title.bold())
            Text(store.requestStatus == .declined ? "Your \(role.rawValue) request was not approved." : "Your \(role.rawValue) request is pending. Profile and sign out are available while an administrator reviews it.").multilineTextAlignment(.center).foregroundStyle(.secondary)
            Label("Requested role: \(role.rawValue)", systemImage: "person.badge.clock")
            if let error = store.requestError { Text(error).font(.footnote).foregroundStyle(.red) }
            if store.requestStatus == .declined { Button("Continue as Member") { store.continueAsMember() }.buttonStyle(.borderedProminent) }
            else { Button("Check status") { Task { await store.syncRoleRequest() } }.buttonStyle(.borderedProminent) }
            Button("View profile") { showProfile = true }.buttonStyle(.bordered)
            Button("Log Out", role: .destructive) { store.logOut() }
        }
        .padding(28)
        .task { await store.syncRoleRequest() }
        .sheet(isPresented: $showProfile) { NavigationStack { ProfileScreen().environmentObject(store) } }
    }
}
struct AccountTabsView: View {
    @EnvironmentObject private var store: AccountStore
    @State private var groups: GroupStore
    @State private var coaches: CoachStore
    init() {
        let notices = NoticeCenter()
        _groups = State(initialValue: GroupStore(notices: notices))
        _coaches = State(initialValue: CoachStore(notices: notices))
    }
    @State private var directoryError: String?
    private func refreshDirectory() async {
        let email = store.profile.email
        groups.currentMemberID = email
        groups.currentMemberName = store.profile.name
        groups.currentCoachID = email
        groups.currentCoachName = store.profile.name
        if store.activeRole == .coach && groups.directory.contains(where: { $0.id.hasPrefix("member-") }) {
            groups.directory = []
            coaches.members = []
        }
        do {
            let repo = ModRepo()
            let coachRows: [Member] = try await repo.matching("users", field: "role", value: "Coach")
            guard email == store.profile.email else { return }
            groups.registeredCoaches = coachRows.filter { !$0.suspended }.map { DirectoryMember(id: $0.id, name: $0.name, username: $0.id, email: $0.id) }
            if store.activeRole == .coach {
                let rows: [Member] = try await repo.matching("users", field: "role", value: "Member")
                guard email == store.profile.email else { return }
                let real = rows.filter { !["sam@example.com", "jo@example.com"].contains($0.id) && !$0.suspended }
                groups.directory = real.map { DirectoryMember(id: $0.id, name: $0.name, username: $0.id, email: $0.id) }
                coaches.members = real.map { row in
                    coaches.members.first { $0.id == row.id } ?? CoachMember(id: row.id, name: row.name, username: row.id, email: row.id, level: .beginner, workoutsThisWeek: 0, weeklyGoal: 3, activeMinutes: 0)
                }
            }
            directoryError = nil
        } catch { directoryError = error.localizedDescription }
    }
    var body: some View {
        TabView {
            Tab("Home", systemImage: "house") { NavigationStack { AccountHomeScreen() } }
            Tab("Features", systemImage: "square.grid.2x2") { IntegratedFeaturesView() }
            Tab("Groups", systemImage: "person.2.fill") { NavigationStack { BrowseGroupsView() } }
            Tab("Profile", systemImage: "person.crop.circle") { NavigationStack { ProfileScreen() } }
            Tab("Notifications", systemImage: "bell") { NavigationStack { NotificationsScreen() } }.badge(store.unreadCount)
            Tab("Settings", systemImage: "gearshape") { NavigationStack { SettingsScreen() } }
        }
        .environment(groups)
        .environment(coaches)
        .task(id: store.profile.email + store.activeRole.rawValue) {
            while !Task.isCancelled {
                await refreshDirectory()
                await coaches.refreshCloud(email: store.profile.email, coach: store.activeRole == .coach)
                await groups.refreshCloud(email: store.profile.email, coach: store.activeRole == .coach)
                groups.notices.refresh(email: store.profile.email, items: groups.cloudNotices() + coaches.cloudNotices(email: store.profile.email, coach: store.activeRole == .coach))
                do { try await Task.sleep(for: .seconds(5)) } catch { break }
            }
        }
        .alert("User directory unavailable", isPresented: Binding(get: { directoryError != nil }, set: { if !$0 { directoryError = nil } })) { Button("OK", role: .cancel) {} } message: { Text(directoryError ?? "") }
        .alert("Coaching synchronization failed", isPresented: Binding(get: { coaches.syncError != nil }, set: { if !$0 { coaches.syncError = nil } })) { Button("OK", role: .cancel) {} } message: { Text(coaches.syncError ?? "") }
        .alert("Group synchronization failed", isPresented: Binding(get: { groups.syncError != nil }, set: { if !$0 { groups.syncError = nil } })) { Button("OK", role: .cancel) {} } message: { Text(groups.syncError ?? "") }
        .onChange(of: store.activeRole, initial: true) { _, role in groups.isCoach = role == .coach }
    }
}
struct AccountHomeScreen: View {
    @EnvironmentObject private var store: AccountStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack { VStack(alignment: .leading) { Text("Good morning,").foregroundStyle(.secondary); Text(store.profile.name.components(separatedBy: " ").first ?? "there").font(.largeTitle.bold()) }; Spacer(); BrandMark().scaleEffect(0.55).frame(width: 50, height: 50) }
                Text("Your daily activity").font(.headline)
                VStack(alignment: .leading, spacing: 10) {
                    HStack { Label("Steps", systemImage: "figure.walk"); Spacer(); Text("6,500 / 10,000") }
                    ProgressView(value: 0.65)
                    HStack { summary("320", "Calories", "flame.fill"); Spacer(); summary("35 min", "Active time", "clock.fill") }
                }.padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
                Text("Quick actions").font(.headline)
                HStack { quickAction("Workout", "figure.strengthtraining.traditional"); quickAction("Log Meal", "fork.knife"); quickAction("Wellness", "heart.text.square") }
                Text("This is sample dashboard content for the Account & Profile sprint.").font(.footnote).foregroundStyle(.secondary)
            }.padding()
        }
        .navigationTitle("VYBE")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { NavigationLink(destination: NotificationsScreen()) { Image(systemName: "bell") } } }
    }
    private func summary(_ value: String, _ label: String, _ icon: String) -> some View { VStack(alignment: .leading) { Label(label, systemImage: icon).font(.caption).foregroundStyle(.secondary); Text(value).font(.title2.bold()) } }
    private func quickAction(_ label: String, _ icon: String) -> some View { Label(label, systemImage: icon).font(.subheadline).frame(maxWidth: .infinity).padding(12).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14)) }
}
struct NotificationsScreen: View {
    @EnvironmentObject private var store: AccountStore
    @State private var selected: VYBENotification?
    private var today: [VYBENotification] { store.notifications.filter { Calendar.current.isDateInToday($0.date) } }
    private var earlier: [VYBENotification] { store.notifications.filter { !Calendar.current.isDateInToday($0.date) } }
    var body: some View {
        List {
            if store.notifications.isEmpty { VYBEEmptyState(title: "You're all caught up", systemImage: "bell.badge", detail: "New activity will appear here.") }
            if !today.isEmpty { Section("Today") { ForEach(today) { row($0) }.onDelete { offsets in remove(offsets, from: today) } } }
            if !earlier.isEmpty { Section("Earlier") { ForEach(earlier) { row($0) }.onDelete { offsets in remove(offsets, from: earlier) } } }
        }
        .navigationTitle("Notifications")
        .sheet(item: $selected) { item in NavigationStack { NotificationDetailView(item: item).toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { selected = nil } } } } }
    }
    @ViewBuilder private func row(_ item: VYBENotification) -> some View {
        Button { store.markRead(item.id); selected = item } label: {
            HStack(alignment: .top, spacing: 12) {
                Circle().fill(item.isRead ? .clear : Color.teal).frame(width: 8, height: 8).padding(.top, 6)
                VStack(alignment: .leading, spacing: 4) { Text(item.title).font(.headline).foregroundStyle(.primary); Text(item.detail).font(.subheadline).foregroundStyle(.secondary); Text(item.date, style: .relative).font(.caption).foregroundStyle(.tertiary) }
            }
        }.buttonStyle(.plain)
    }
    private func remove(_ offsets: IndexSet, from items: [VYBENotification]) { for index in offsets { store.deleteNotification(items[index].id) } }
}
struct NotificationDetailView: View {
    let item: VYBENotification
    var body: some View { VStack(alignment: .leading, spacing: 12) { Text(item.title).font(.title2.bold()); Text(item.detail).foregroundStyle(.secondary); Text("This notification is sample content. Navigation targets are connected as the rest of VYBE features are implemented.").font(.footnote).foregroundStyle(.secondary); Spacer() }.padding().navigationTitle("Notification") }
}
struct ProfileScreen: View {
    @EnvironmentObject private var store: AccountStore
    @State private var edit = false
    var body: some View {
        List {
            Section { HStack(spacing: 16) { Image(systemName: "person.crop.circle.fill").font(.system(size: 54)).foregroundStyle(.teal); VStack(alignment: .leading) { Text(store.profile.name).font(.title3.bold()); Text("@\(store.profile.username)").foregroundStyle(.secondary); Text(store.profile.fitnessLevel.rawValue).font(.caption).foregroundStyle(.secondary) } } }
            Section("About") { Text(store.profile.bio.isEmpty ? "Add a short bio." : store.profile.bio); LabeledContent("Email", value: store.profile.email); LabeledContent("Profile visibility", value: store.profile.privacy.rawValue) }
            Section { Button("Edit Profile") { edit = true } }
        }
        .navigationTitle("Profile")
        .sheet(isPresented: $edit) { ProfileEditSheet().environmentObject(store) }
    }
}
struct ProfileEditSheet: View {
    @EnvironmentObject private var store: AccountStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var username = ""
    @State private var bio = ""
    @State private var level: AccountFitnessLevel = .beginner
    @State private var privacy: ProfilePrivacy = .members
    @State private var photo: PhotosPickerItem?
    @State private var alertText = ""
    @State private var showAlert = false
    var body: some View {
        NavigationStack {
            Form {
                Section { PhotosPicker(selection: $photo, matching: .images) { Label("Change profile picture", systemImage: "camera") }; Text("Photo selection is a UI demo; image upload is not connected.").font(.footnote).foregroundStyle(.secondary) }
                Section("Personal information") { TextField("Full name", text: $name); TextField("Username", text: $username).textInputAutocapitalization(.never); TextField("About you", text: $bio, axis: .vertical); Picker("Fitness level", selection: $level) { ForEach(AccountFitnessLevel.allCases) { Text($0.rawValue).tag($0) } }; Picker("Privacy", selection: $privacy) { ForEach(ProfilePrivacy.allCases) { Text($0.rawValue).tag($0) } } }
            }
            .navigationTitle("Edit Profile")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } } }
            .onAppear { name = store.profile.name; username = store.profile.username; bio = store.profile.bio; level = store.profile.fitnessLevel; privacy = store.profile.privacy }
            .alert("Profile", isPresented: $showAlert) { Button("OK", role: .cancel) {} } message: { Text(alertText) }
        }
    }
    private func save() { if let error = store.updateProfile(name: name, username: username, bio: bio, level: level, privacy: privacy) { alertText = error; showAlert = true } else { dismiss() } }
}
struct SettingsScreen: View {
    @State private var accountError = ""
    @State private var showAccountError = false
    @EnvironmentObject private var store: AccountStore
    @State private var showDelete = false
    @State private var showPassword = false
    @State private var showInfo = false
    var body: some View {
        Form {
            Section("Account") { NavigationLink("Personal information") { ProfileScreen() }; Button("Reset password") { Task { accountError = await store.resetPassword(email: store.profile.email); showAccountError = true } } }
            Section("Preferences") {
                Picker("Profile visibility", selection: Binding(get: { store.profile.privacy }, set: { store.profile.privacy = $0 })) { ForEach(ProfilePrivacy.allCases) { Text($0.rawValue).tag($0) } }
                Toggle("Workout notifications", isOn: Binding(get: { store.preferences.workouts }, set: { store.preferences.workouts = $0 }))
                Toggle("Challenge notifications", isOn: Binding(get: { store.preferences.challenges }, set: { store.preferences.challenges = $0 }))
                Toggle("Community notifications", isOn: Binding(get: { store.preferences.community }, set: { store.preferences.community = $0 }))
                Toggle("Wellness reminders", isOn: Binding(get: { store.preferences.wellness }, set: { store.preferences.wellness = $0 }))
            }
            Section("Session") { Button("Log Out", role: .destructive) { store.logOut() }; Button("Delete Account", role: .destructive) { showDelete = true } }
            Section { Text("VYBE · Move better. Feel better.").frame(maxWidth: .infinity).font(.footnote).foregroundStyle(.secondary) }
        }
        .navigationTitle("Settings")
        .alert("Change password", isPresented: $showPassword) { Button("OK", role: .cancel) { showInfo = true } } message: { Text("Password changes require Firebase re-authentication. This demo does not store passwords.") }
        .alert("Delete account?", isPresented: $showDelete) { Button("Cancel", role: .cancel) {}; Button("Delete", role: .destructive) { Task { if let error = await store.deleteAccount() { accountError = error; showAccountError = true } } } } message: { Text("This deletes your sign-in account and clears local profile data. Cloud records are not automatically deleted.") }
        .alert("Account", isPresented: $showAccountError) { Button("OK", role: .cancel) {} } message: { Text(accountError) }
    }
}
