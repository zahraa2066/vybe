import SwiftUI
import Combine
@preconcurrency import FirebaseFirestore
import FirebaseAuth

// Feature 2: moderation, role approval and user management.
struct ModerationPost: Identifiable { let id, type, author, email, text: String }
let samplePosts = [
    ModerationPost(id: "p1", type: "ModerationPost", author: "Sam Lee", email: "sam@example.com", text: "Buy cheap followers now!"),
    ModerationPost(id: "c1", type: "Comment", author: "Jo Park", email: "jo@example.com", text: "You will never keep up."),
    ModerationPost(id: "pr1", type: "Challenge proof", author: "Sam Lee", email: "sam@example.com", text: "Step screenshot: 10,200 steps"),
    ModerationPost(id: "ai1", type: "AI reply", author: "VYBE Assistant", email: "assistant@vybe.app", text: "Try a short walk today.\nThis is not medical advice.")
]
let guidelines = ["Spam": "No advertising or repeated content.", "Harassment": "Treat every member with respect.",
                  "Inappropriate": "Keep content safe and fitness related.", "Other": "Follow the community guidelines."]

struct Report: Identifiable, Codable, Sendable {
    var id, targetID, type, content, author, authorEmail, reporter, reason, note: String
    var status = "open", outcome = "", adminNote = "", createdAt = Date()
}
struct Member: Identifiable, Codable, Sendable {
    var id, name, role: String // id is the email
    var until = Date(timeIntervalSince1970: 0), warnings = 0
    var suspended: Bool { until > Date() }
}
struct ModerationNotice: Codable, Sendable { var to: String; var item: VYBENotification }

struct ModRepo: Sendable {
    func all<T: Decodable & Sendable>(_ name: String) async throws -> [T] {
        try await Firestore.firestore().collection(name).getDocuments().documents.compactMap { try? $0.data(as: T.self) }
    }
    func matching<T: Decodable & Sendable>(_ name: String, field: String, value: String) async throws -> [T] {
        try await Firestore.firestore().collection(name).whereField(field, isEqualTo: value).getDocuments().documents.compactMap { try? $0.data(as: T.self) }
    }
    func save<T: Encodable & Sendable>(_ value: T, _ name: String, _ id: String) async throws {
        let data = try Firestore.Encoder().encode(value)
        try await Firestore.firestore().collection(name).document(id).setData(data, merge: true)
    }
    func delete(_ name: String, _ id: String) async throws { try await Firestore.firestore().collection(name).document(id).delete() }
}

@MainActor final class ModStore: ObservableObject {
    @Published var reports: [Report] = []
    @Published var members: [Member] = []
    @Published var requests: [RoleRequest] = []
    @Published var error: String?
    let repo = ModRepo()
    var open: [Report] { reports.filter { $0.status == "open" }.sorted { $0.createdAt > $1.createdAt } }
    var pending: [RoleRequest] { requests.filter { $0.status == .pending } }
    func hidden(_ id: String) -> Bool { reports.contains { $0.targetID == id && $0.outcome == "Removed" } }

    func run(_ work: () async throws -> Void) async {
        do { try await work(); error = nil } catch { self.error = error.localizedDescription }
    }
    func load(_ account: AccountStore) async {
        await run {
            if !account.isAdmin {
                reports = try await repo.matching("reports", field: "reporter", value: account.profile.email)
                members = try await repo.matching("users", field: "id", value: account.profile.email)
                return
            }
            reports = try await repo.all("reports")
            members = try await repo.all("users")
            requests = try await account.roleRequests.all()
            // Seed only the four existing university test accounts and approved requests.
            var known = [Member(id: account.profile.email, name: account.profile.name, role: "Admin")]
            known += requests.filter { $0.status == .approved }.map { Member(id: $0.id, name: $0.name, role: $0.status == .approved ? $0.role.rawValue : "Member") }
            for var entry in known {
                if let index = members.firstIndex(where: { $0.id == entry.id }) {
                    entry.until = members[index].until
                    entry.warnings = members[index].warnings
                    if entry.role == "Admin" || (requests.contains { $0.id == entry.id && $0.status == .approved } && members[index].role != entry.role) {
                        if entry.role == "Admin" { entry.until = Date(timeIntervalSince1970: 0) }
                        try await repo.save(entry, "users", entry.id)
                        members[index] = entry
                    }
                } else {
                    try await repo.save(entry, "users", entry.id)
                    members.append(entry)
                }
            }

        }
    }
    func notify(_ email: String, _ title: String, _ detail: String) async throws {
        let item = VYBENotification(title: title, detail: detail, date: Date())
        try await repo.save(ModerationNotice(to: email, item: item), "notices", item.id.uuidString)
    }
    func receive(_ account: AccountStore) async {
        await run {
            let all: [ModerationNotice] = try await repo.matching("notices", field: "to", value: account.profile.email)
            for n in all where n.to == account.profile.email {
                account.notifications.insert(n.item, at: 0)
                try await repo.delete("notices", n.item.id.uuidString)
            }
        }
    }
    func report(_ p: ModerationPost, type: String, reason: String, note: String, by email: String) async -> String {
        let target = type == "Account" ? p.email : p.id
        let id = "\(target)_\(email)"
        var message = "Report sent."
        await run {
            let existing: [Report] = try await repo.matching("reports", field: "reporter", value: email)
            if existing.contains(where: { $0.id == id }) { message = "You already reported this."; return }
            let r = Report(id: id, targetID: target, type: type, content: type == "Account" ? p.author : p.text, author: p.author, authorEmail: p.email, reporter: email, reason: reason, note: note)
            try await repo.save(r, "reports", id)

        }
        return error ?? message
    }
    func save(_ m: Member) async { await run { try await repo.save(m, "users", m.id) }; if let i = members.firstIndex(where: { $0.id == m.id }) { members[i] = m } }
    func suspend(_ m: Member, days: Int, note: String) async {
        var m = m
        m.until = days == 0 ? Date(timeIntervalSince1970: 0) : Date().addingTimeInterval(Double(days) * 86400)
        await save(m)
        await run {
            let log = ["userId": m.id, "action": days == 0 ? "Reinstated" : "Suspended \(days) days", "note": note]
            try await repo.save(log, "moderationActions", UUID().uuidString)
            try await notify(m.id, days == 0 ? "Suspension lifted" : "Account suspended", days == 0 ? "You can post again." : "Posting is disabled for \(days) days. \(note)")
        }
    }
    // Closes every open report on the same item.
    func act(_ r: Report, _ action: String, note: String, days: Int = 0) async {
        let member = members.first { $0.id == r.authorEmail }
        if action == "Suspended", let member { await suspend(member, days: days, note: note) }
        if action == "Warned", var m = member { m.warnings += 1; await save(m) }
        await run {
            for var item in open where item.targetID == r.targetID {
                item.status = "closed"; item.outcome = action; item.adminNote = note
                try await repo.save(item, "reports", item.id)
                try await notify(item.reporter, "Report outcome", action == "Dismissed" ? "No action needed" : "Action taken")
            }
            if action != "Dismissed" {
                try await repo.save(["userId": r.authorEmail, "action": action, "note": note], "moderationActions", UUID().uuidString)
                try await notify(r.authorEmail, "Moderation: \(action)", guidelines[r.reason] ?? "")
            }
        }
        if let e = error { error = "Couldn't save: \(e)" } else { await reload() }
    }
    func reload() async { await run { if Auth.auth().currentUser?.email == "admin@example.com" { reports = try await repo.all("reports") } else if let email = Auth.auth().currentUser?.email { reports = try await repo.matching("reports", field: "reporter", value: email) } } }
    func update(_ r: Report) async { await run { try await repo.save(r, "reports", r.id) }; await reload() }
    func decide(_ q: RoleRequest, approve: Bool, reason: String, _ account: AccountStore) async {
        await run {
            var q = q; q.status = approve ? .approved : .declined
            try await account.roleRequests.save(q)
            try await repo.save(["reason": reason], "roleRequests", q.id)
            if approve { var member = members.first { $0.id == q.id } ?? Member(id: q.id, name: q.name, role: q.role.rawValue); member.role = q.role.rawValue; try await repo.save(member, "users", q.id) }
            try await notify(q.email, "Role request \(approve ? "approved" : "rejected")", approve ? "You are now a \(q.role.rawValue)." : reason)
        }
        await load(account)
    }
}

struct RetrySection: View {
    let error: String?; let retry: () async -> Void
    var body: some View {
        if let error { Section { Text(error).foregroundStyle(.red); Button("Retry") { Task { await retry() } } } }
    }
}

struct AdminDashboardView: View {
    @EnvironmentObject private var account: AccountStore
    @StateObject private var mod = ModStore()
    var body: some View {
        List {
            RetrySection(error: mod.error) { await mod.load(account) }
            Section("Overview") {
                LabeledContent("Open reports", value: "\(mod.open.count)")
                LabeledContent("Pending approvals", value: "\(mod.pending.count)")
                LabeledContent("Suspended users", value: "\(mod.members.filter { !["sam@example.com", "jo@example.com"].contains($0.id) && $0.suspended }.count)")
                ForEach(["Member", "Coach", "Advisor"], id: \.self) { role in LabeledContent("\(role)s", value: "\(mod.members.filter { !["sam@example.com", "jo@example.com"].contains($0.id) && $0.role == role }.count)") }
            }
            Section("Manage") {
                NavigationLink { ModerationView(mod: mod) } label: { Label("Moderation", systemImage: "flag") }
                NavigationLink { ApprovalsView(mod: mod) } label: { Label("Role approvals", systemImage: "person.badge.clock") }
                NavigationLink { UsersView(mod: mod) } label: { Label("User management", systemImage: "person.2") }
            }
        }
        .navigationTitle("Admin")
        .task { await mod.load(account) }
        .refreshable { await mod.load(account) }
    }
}

struct ModerationView: View {
    @ObservedObject var mod: ModStore
    var body: some View {
        List {
            Section("Open cases") {
                LabeledContent("Reported posts", value: "\(mod.open.filter { $0.type != "Account" }.count)")
                LabeledContent("Reported accounts", value: "\(mod.open.filter { $0.type == "Account" }.count)")
                if mod.open.isEmpty { VYBEEmptyState(title: "No open reports", systemImage: "checkmark.shield", detail: "New reports will appear here.") }
                ForEach(mod.open) { link($0) }
            }
            Section("Closed") { ForEach(mod.reports.filter { $0.status != "open" }) { link($0) } }
        }
        .navigationTitle("Moderation")
    }
    private func link(_ r: Report) -> some View {
        NavigationLink { ReviewView(mod: mod, report: r) } label: { VStack(alignment: .leading) { Text("\(r.type) by \(r.author)").font(.headline); Text("\(r.reason) \(r.outcome)").font(.caption).foregroundStyle(.secondary) } }
    }
}

struct ReviewView: View {
    @ObservedObject var mod: ModStore
    let report: Report
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var confirm: (action: String, days: Int)?
    private var exists: Bool { report.type == "Account" ? mod.members.contains { $0.id == report.authorEmail } : samplePosts.contains { $0.id == report.targetID } }
    private var noNote: Bool { note.trimmingCharacters(in: .whitespaces).isEmpty }
    var body: some View {
        Form {
            RetrySection(error: mod.error) { await mod.reload() }
            Section("Content") { Text(exists ? report.content : "Content no longer exists") }
            Section("Report") {
                LabeledContent("Reason", value: report.reason)
                if !report.note.isEmpty { Text(report.note) }
                LabeledContent("Number of reports", value: "\(mod.reports.filter { $0.targetID == report.targetID }.count)")
                Text(guidelines[report.reason] ?? "")
            }
            Section("Poster history") {
                LabeledContent("Warnings", value: "\(mod.members.first { $0.id == report.authorEmail }?.warnings ?? 0)")
                LabeledContent("Past reports", value: "\(mod.reports.filter { $0.authorEmail == report.authorEmail }.count)")
            }
            Section("Moderation note") { TextField("Required to remove or suspend", text: $note, axis: .vertical) }
            if report.status == "open" {
                Section("Action") {
                    if !exists { Button("Close report") { apply("Dismissed") } }
                    else {
                        if report.type != "Account" { Button("Remove content", role: .destructive) { apply("Removed") }.disabled(noNote) }
                        Button("Dismiss report") { apply("Dismissed") }
                        if mod.members.contains(where: { $0.id == report.authorEmail }) {
                            Button("Warn user") { confirm = ("Warned", 0) }
                            ForEach([1, 7, 30], id: \.self) { d in Button("Suspend \(d) day\(d == 1 ? "" : "s")", role: .destructive) { confirm = ("Suspended", d) }.disabled(noNote) }
                        }
                    }
                }
            } else {
                Section {
                    Button("Save note") { var r = report; r.adminNote = note; Task { await mod.update(r); dismiss() } }
                    if report.outcome == "Removed" { Button("Restore content") { Task { for var r in mod.reports where r.targetID == report.targetID && r.outcome == "Removed" { r.outcome = "Restored"; await mod.update(r) }; dismiss() } } }
                }
            }
        }
        .navigationTitle("Report Review")
        .onAppear { note = report.adminNote }
        .alert("Are you sure?", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } })) {
            Button("Cancel", role: .cancel) {}
            Button("Confirm", role: .destructive) { if let c = confirm { apply(c.action, c.days) } }
        }
    }
    private func apply(_ action: String, _ days: Int = 0) {
        Task { await mod.act(report, action, note: note, days: days); if mod.error == nil { dismiss() } }
    }
}

struct ApprovalsView: View {
    @EnvironmentObject private var account: AccountStore
    @ObservedObject var mod: ModStore
    @State private var rejecting: RoleRequest?
    @State private var reason = ""
    var body: some View {
        List {
            RetrySection(error: mod.error) { await mod.load(account) }
            if mod.pending.isEmpty { VYBEEmptyState(title: "No pending approvals", systemImage: "person.badge.clock", detail: "Coach and Advisor requests appear here.") }
            ForEach(mod.pending) { q in
                VStack(alignment: .leading, spacing: 6) {
                    Text(q.name).font(.headline)
                    Text("\(q.email) · \(q.role.rawValue)").font(.subheadline).foregroundStyle(.secondary)
                    Text(q.requestedAt, format: .dateTime.day().month().year()).font(.caption)
                    HStack {
                        Button("Approve") { Task { await mod.decide(q, approve: true, reason: "", account) } }.buttonStyle(.borderedProminent)
                        Button("Reject", role: .destructive) { reason = ""; rejecting = q }.buttonStyle(.bordered)
                    }
                }
            }
        }
        .navigationTitle("Role Approvals")
        .alert("Reason for rejection", isPresented: Binding(get: { rejecting != nil }, set: { if !$0 { rejecting = nil } })) {
            TextField("Reason (required)", text: $reason)
            Button("Cancel", role: .cancel) {}
            Button("Reject", role: .destructive) { if let q = rejecting { Task { await mod.decide(q, approve: false, reason: reason, account) } } }
                .disabled(reason.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}

struct UsersView: View {
    @ObservedObject var mod: ModStore
    @EnvironmentObject private var account: AccountStore
    @State private var search = ""
    @State private var filter = "All"
    private var shown: [Member] {
        mod.members.filter { m in
            (!["sam@example.com", "jo@example.com"].contains(m.id)) &&
            (search.isEmpty || m.name.localizedCaseInsensitiveContains(search) || m.id.localizedCaseInsensitiveContains(search)) &&
            (filter == "All" || (filter == "Suspended" && m.suspended) || (filter == "Reported" && mod.reports.contains { $0.authorEmail == m.id }) || (filter == "Pending" && mod.pending.contains { $0.id == m.id }))
        }
    }
    var body: some View {
        List {
            Picker("Filter", selection: $filter) { ForEach(["All", "Reported", "Suspended", "Pending"], id: \.self) { Text($0) } }.pickerStyle(.segmented)
            if shown.isEmpty { Text("No users found").foregroundStyle(.secondary) }
            ForEach(shown) { m in
                VStack(alignment: .leading, spacing: 6) {
                    Text(m.name).font(.headline)
                    Text(m.id).font(.subheadline).foregroundStyle(.secondary)
                    if m.suspended { Text("Suspended until \(m.until.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.red) }
                    if m.role == "Admin" || m.id == account.profile.email { LabeledContent("Role", value: "Admin"); Text("Admin accounts cannot be changed here.").font(.caption) }
                    else {
                        LabeledContent("Role", value: m.role)
                        Menu(m.suspended ? "Change suspension" : "Suspend") {
                            ForEach([1, 7, 30], id: \.self) { d in Button("\(d) days from now") { Task { await mod.suspend(m, days: d, note: "Set by administrator.") } } }
                            if m.suspended { Button("Reinstate") { Task { await mod.suspend(m, days: 0, note: "") } } }
                        }
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Name or email")
        .navigationTitle("Users")
        .refreshable { await mod.load(account) }
    }
}

struct CommunityScreen: View {
    @EnvironmentObject private var account: AccountStore
    @StateObject private var mod = ModStore()
    @State private var target: (post: ModerationPost, type: String)?
    @State private var reason = "Spam"
    @State private var note = ""
    @State private var result: String?
    var body: some View {
        List {
            RetrySection(error: mod.error) { await mod.load(account) }
            ForEach(samplePosts.filter { !mod.hidden($0.id) }) { p in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) { Text(p.author).font(.headline); Text(p.text); Text(p.type).font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    Menu {
                        Button("Report") { open(p, p.type) }
                        if p.type != "AI reply" { Button("Report account") { open(p, "Account") } }
                    } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }.accessibilityLabel("More options")
                }
            }
        }
        .navigationTitle("Community")
        .task { await mod.load(account) }
        .refreshable { await mod.load(account) }
        .sheet(isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } })) {
            NavigationStack {
                Form {
                    Picker("Reason", selection: $reason) { ForEach(["Spam", "Harassment", "Inappropriate", "Other"], id: \.self) { Text($0) } }
                    TextField("Note (optional)", text: $note, axis: .vertical)
                }
                .navigationTitle("Report")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { target = nil } }
                    ToolbarItem(placement: .confirmationAction) { Button("Submit") { submit() } }
                }
            }
        }
        .alert(result ?? "", isPresented: Binding(get: { result != nil }, set: { if !$0 { result = nil } })) { Button("OK") {} }
    }
    private func open(_ p: ModerationPost, _ type: String) { reason = "Spam"; note = ""; target = (p, type) }
    private func submit() {
        guard let t = target else { return }
        target = nil
        Task { result = await mod.report(t.post, type: t.type, reason: reason, note: note, by: account.profile.email); await mod.reload() }
    }
}

// Delivers notices and shows the read-only banner. Expired suspensions lift by date.
struct ModerationStatus: ViewModifier {
    @EnvironmentObject private var account: AccountStore
    @StateObject private var mod = ModStore()
    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top) {
                if let me = mod.members.first(where: { $0.id == account.profile.email }), me.suspended {
                    Text("Your account is suspended. Posting is disabled.").font(.footnote).padding(8).frame(maxWidth: .infinity).background(.thinMaterial)
                }
            }
            .task { await mod.load(account); await mod.receive(account) }
    }
}
