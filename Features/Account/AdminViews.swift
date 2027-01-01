import SwiftUI

struct AdminGateView: View {
    @EnvironmentObject private var store: AccountStore
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var error = ""
    var body: some View {
        NavigationStack { Form {
            SecureField("Admin password", text: $password)
            Button("Log In") { Task { if let message = await store.signIn(email: "admin@example.com", password: password) { error = message } else { dismiss() } } }
            if !error.isEmpty { Text(error).foregroundStyle(.red) }
        }.navigationTitle("Admin Access") }
    }
}

struct AdminRequestsView: View {
    @EnvironmentObject private var store: AccountStore
    @State private var requests: [RoleRequest] = []
    @State private var errorText: String?

    var body: some View {
        List {
            if let errorText { Text(errorText).foregroundStyle(.red) }
            section("Coach (trainer) requests", role: .coach)
            section("Advisor requests", role: .advisor)
        }
        .navigationTitle("Pending Requests")
        .task { await load() }
        .refreshable { await load() }
    }

    private func section(_ title: String, role: AccountRole) -> some View {
        let pending = requests.filter { $0.role == role && $0.status == .pending }
            .sorted { $0.requestedAt < $1.requestedAt }
        return Section(title) {
            if pending.isEmpty { Text("No pending requests").foregroundStyle(.secondary) }
            ForEach(pending) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.name).font(.headline)
                    Text(item.email).font(.subheadline).foregroundStyle(.secondary)
                    Text(item.requestedAt, format: .dateTime.day().month().hour().minute()).font(.caption)
                    HStack {
                        Button("Approve") { decide(item, .approved) }.buttonStyle(.borderedProminent)
                        Button("Decline", role: .destructive) { decide(item, .declined) }.buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private func load() async {
        do {
            requests = try await store.roleRequests.all()
            errorText = nil
        } catch { errorText = "Couldn't load requests: \(error.localizedDescription)" }
    }

    private func decide(_ item: RoleRequest, _ status: RequestStatus) {
        var updated = item
        updated.status = status
        Task {
            do {
                try await store.roleRequests.save(updated)
                await load()
            } catch { errorText = "Couldn't save: \(error.localizedDescription)" }
        }
    }
}
