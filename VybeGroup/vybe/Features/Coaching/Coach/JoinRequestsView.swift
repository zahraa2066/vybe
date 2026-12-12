//
//  JoinRequestsView.swift
//  vybe
//
//  Created by fatema on 12/12/2026.
//

import SwiftUI

/// Coach screen: approve or decline requests to join private groups.
struct JoinRequestsView: View {
    @Environment(GroupStore.self) private var store

    var body: some View {
        let requests = store.requests(forCoach: store.currentCoachID)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(requests.count) pending · Private group requests")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)

                if requests.isEmpty {
                    ContentUnavailableView("No pending requests", systemImage: "tray",
                                           description: Text("New requests to join your private groups will appear here."))
                } else {
                    ForEach(requests) { request in
                        RequestRow(request: request)
                    }
                }
            }
            .padding(VYBELayout.screenMargin)
        }
        .vybeScreen()
        .navigationTitle("Join Requests")
    }
}

private struct RequestRow: View {
    @Environment(GroupStore.self) private var store
    let request: JoinRequest

    var body: some View {
        let groupName = store.group(withID: request.groupID)?.name ?? "Unknown group"

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                AvatarInitials(name: request.memberName)
                VStack(alignment: .leading, spacing: 2) {
                    Text(request.memberName)
                        .font(.vybe(14, .semibold))
                        .foregroundStyle(VYBEColor.text)
                    Text("Wants to join \(groupName)")
                        .font(.vybe(12))
                        .foregroundStyle(VYBEColor.subtext)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                OutlineButton(title: "Decline") { store.decline(request) }
                PrimaryButton(title: "Approve") { store.approve(request) }
            }
        }
        .vybeCard()
    }
}

#Preview {
    NavigationStack { JoinRequestsView() }
        .environment(GroupStore())
}
