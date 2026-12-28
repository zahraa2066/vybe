//
//  GroupDetailView.swift
//  vybe
//
//  Created by fatema on 05/12/2026.
//

import SwiftUI

/// Figma "Group Detail · Member": details, join / request / leave, roster link, and events with "Going".
struct GroupDetailView: View {
    @Environment(GroupStore.self) private var store
    let groupID: UUID
    @State private var errorMessage: String?
    @State private var confirmLeave = false

    var body: some View {
        Group {
            if let group = store.group(withID: groupID) {
                content(group)
            } else {
                ContentUnavailableView("This group is no longer available", systemImage: "person.3")
            }
        }
        .vybeScreen()
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ group: FitnessGroup) -> some View {
        let status = store.status(of: group)
        // A private group only shows its events to members.
        let canSeeEvents = group.type == .publicGroup || status == .member

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("\(group.interestText.uppercased()) · \(group.type.rawValue.uppercased()) GROUP")
                    .font(.vybe(11, .semibold))
                    .foregroundStyle(VYBEColor.subtext)
                Text(group.name)
                    .font(.vybe(24, .bold))
                    .foregroundStyle(VYBEColor.green)
                Text("\(group.memberCount) members")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)
                Text(group.description)
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.text)
                Text("Led by Coach \(group.coachName)")
                    .font(.vybe(13, .medium))
                    .foregroundStyle(VYBEColor.subtext)

                actionButton(group, status: status)

                if status == .member {
                    NavigationLink {
                        GroupMembersView(groupID: group.id)
                    } label: {
                        HStack {
                            Text("See who's in this group")
                                .font(.vybe(14, .medium))
                                .foregroundStyle(VYBEColor.green)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12))
                                .foregroundStyle(VYBEColor.subtext)
                        }
                        .vybeCard()
                    }
                    .buttonStyle(.plain)
                }

                if canSeeEvents {
                    eventsSection(group, status: status)
                } else {
                    Text("Request to join to see this group's events.")
                        .font(.vybe(13))
                        .foregroundStyle(VYBEColor.subtext)
                }
            }
            .padding(VYBELayout.screenMargin)
        }
        .alert("Something went wrong",
               isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .confirmationDialog("Leave \(group.name)?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Leave Group", role: .destructive) { store.leave(group) }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder
    private func actionButton(_ group: FitnessGroup, status: MembershipStatus) -> some View {
        switch status {
        case .notJoined:
            PrimaryButton(title: group.type == .publicGroup ? "Join Group" : "Request to Join") {
                do { try store.join(group) } catch { errorMessage = error.localizedDescription }
            }
        case .requested:
            PrimaryButton(title: "Request sent", isEnabled: false) {}
        case .declined:
            VStack(alignment: .leading, spacing: 8) {
                Text("Your last request was declined. You can ask again.")
                    .font(.vybe(13))
                    .foregroundStyle(VYBEColor.error)
                PrimaryButton(title: "Request Again") {
                    do { try store.join(group) } catch { errorMessage = error.localizedDescription }
                }
            }
        case .member:
            OutlineButton(title: "Leave Group") { confirmLeave = true }
        }
    }

    private func eventsSection(_ group: FitnessGroup, status: MembershipStatus) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Events · \(group.events.count) upcoming")
                .font(.vybe(16, .semibold))
                .foregroundStyle(VYBEColor.text)
            if group.events.isEmpty {
                Text("No events yet.")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)
            }
            ForEach(group.events) { event in
                eventCard(event, in: group, status: status)
            }
        }
    }

    private func eventCard(_ event: GroupEvent, in group: FitnessGroup, status: MembershipStatus) -> some View {
        let isGoing = event.goingIDs.contains(store.currentMemberID)

        return HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(event.date.formatted(.dateTime.month(.abbreviated)).uppercased())
                    .font(.vybe(11, .semibold))
                Text(event.date.formatted(.dateTime.day()))
                    .font(.vybe(20, .bold))
            }
            .foregroundStyle(VYBEColor.green)
            .frame(width: 52, height: 56)
            .background(VYBEColor.tile, in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title).font(.vybe(14, .semibold)).foregroundStyle(VYBEColor.text)
                Text(event.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()))
                    .font(.vybe(12)).foregroundStyle(VYBEColor.subtext)
                Text("\(event.place) · \(event.goingIDs.count) going")
                    .font(.vybe(12)).foregroundStyle(VYBEColor.subtext)
            }
            Spacer(minLength: 0)

            if status == .member {
                Button(isGoing ? "Going ✓" : "Going") {
                    store.toggleGoing(event, in: group)
                }
                .font(.vybe(12, .semibold))
                .buttonStyle(.bordered)
            }
        }
        .vybeCard()
    }
}

#Preview {
    let store = GroupStore()
    NavigationStack { GroupDetailView(groupID: store.groups[0].id) }
        .environment(store)
}
