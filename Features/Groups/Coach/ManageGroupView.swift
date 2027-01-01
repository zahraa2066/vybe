import SwiftUI

/// Coach: analytics, invites, events and members for one group.
struct ManageGroupView: View {
    @Environment(GroupStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let groupID: UUID

    @State private var showInvite = false
    @State private var inviteSearch = ""
    @State private var inviteMessage: String?
    @State private var inviteIsError = false
    @State private var showEvent = false
    @State private var memberToRemove: GroupMember?
    @State private var eventToEdit: GroupEvent?
    @State private var eventToDelete: GroupEvent?
    @State private var confirmDelete = false

    var body: some View {
        Group {
            if let group = store.group(withID: groupID), store.canManage(group) {
                content(group)
            } else {
                ContentUnavailableView("This group is no longer available", systemImage: "person.3")
            }
        }
        .vybeScreen()
        .navigationTitle("Manage Group")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ group: FitnessGroup) -> some View {
        let pending = store.requests.filter { $0.groupID == group.id }.count

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(group.name)
                        .font(.vybe(24, .bold))
                        .foregroundStyle(VYBEColor.green)
                    Spacer()
                    Pill(text: group.type.rawValue)
                }
                Text(group.description)
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.text)

                if !group.meetingSchedule.isEmpty {
                    Label(group.meetingSchedule, systemImage: "calendar")
                        .font(.vybe(13, .medium))
                        .foregroundStyle(VYBEColor.text)
                }
                if !group.activities.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(group.activities) { activity in Pill(text: activity.rawValue) }
                        }
                    }
                }
                if !group.whatToBring.isEmpty { BringChip(text: group.whatToBring) }

                HStack(spacing: 10) {
                    StatTile(value: "\(group.memberCount)", label: "Members")
                    StatTile(value: "\(group.events.count)", label: "Events")
                    StatTile(value: "\(pending)", label: "Requests")
                }

                NavigationLink {
                    GroupAnalyticsView(groupID: group.id)
                } label: {
                    HStack {
                        Image(systemName: "chart.bar")
                            .foregroundStyle(VYBEColor.green)
                        Text("Group analytics")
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

                if group.type == .privateGroup {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Join requests (\(pending))").font(.headline)
                        if pending == 0 { Text("No pending requests").foregroundStyle(VYBEColor.subtext) }
                        ForEach(store.requests.filter { $0.groupID == group.id }) { request in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(request.memberName).font(.headline)
                                HStack {
                                    OutlineButton(title: "Decline") { store.decline(request) }
                                    PrimaryButton(title: "Approve") { store.approve(request) }
                                }
                            }.vybeCard()
                        }
                    }
                }
                inviteSection(group)
                GroupExtrasView(group: group, coach: true)
                eventsSection(group)
                membersSection(group)

                OutlineButton(title: "Delete Group", isDestructive: true) { confirmDelete = true }
            }
            .padding(VYBELayout.screenMargin)
        }
        .sheet(isPresented: $showEvent) {
            NavigationStack { CreateEventView(groupID: group.id) }
        }
        .sheet(item: $eventToEdit) { event in
            NavigationStack { CreateEventView(groupID: group.id, event: event) }
        }
        .confirmationDialog("Remove \(memberToRemove?.name ?? "this member")?",
                            isPresented: Binding(get: { memberToRemove != nil },
                                                 set: { if !$0 { memberToRemove = nil } }),
                            titleVisibility: .visible) {
            Button("Remove Member", role: .destructive) {
                if let member = memberToRemove { store.removeMember(member, from: group) }
                memberToRemove = nil
            }
            Button("Cancel", role: .cancel) { memberToRemove = nil }
        }
        .confirmationDialog("Delete this event?",
                            isPresented: Binding(get: { eventToDelete != nil },
                                                 set: { if !$0 { eventToDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete Event", role: .destructive) {
                if let event = eventToDelete { store.deleteEvent(event, in: group) }
                eventToDelete = nil
            }
            Button("Cancel", role: .cancel) { eventToDelete = nil }
        }
        .confirmationDialog("Delete \(group.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Group", role: .destructive) {
                store.deleteGroup(group)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Members will lose access to this group.")
        }
    }

    // MARK: - Invite (names only show while the coach is searching)

    private func inviteSection(_ group: FitnessGroup) -> some View {
        let query = inviteSearch.trimmed
        let people = store.invitable(for: group, search: query)

        return VStack(alignment: .leading, spacing: 10) {
            OutlineButton(title: showInvite ? "Close invite" : "Invite a member") {
                showInvite.toggle()
                inviteSearch = ""
                inviteMessage = nil
            }

            if showInvite {
                VYBETextField(label: "Search for a member", placeholder: "Type a name, username or email",
                              text: $inviteSearch)

                if let inviteMessage {
                    Text(inviteMessage)
                        .font(.vybe(12))
                        .foregroundStyle(inviteIsError ? VYBEColor.error : VYBEColor.green)
                }

                if people.isEmpty {
                    Text("No member found.")
                        .font(.vybe(13))
                        .foregroundStyle(VYBEColor.subtext)
                }

                ForEach(people) { person in
                    HStack(spacing: 12) {
                        AvatarInitials(name: person.name, size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(person.name)
                                .font(.vybe(14, .semibold))
                                .foregroundStyle(VYBEColor.text)
                            Text("@\(person.username)")
                                .font(.vybe(12))
                                .foregroundStyle(VYBEColor.subtext)
                        }
                        Spacer(minLength: 0)
                        Button("Invite") { invite(person, to: group) }
                            .font(.vybe(12, .semibold))
                            .buttonStyle(.borderedProminent)
                            .tint(VYBEColor.green)
                    }
                    .vybeCard()
                }
            }
        }
    }

    private func invite(_ person: DirectoryMember, to group: FitnessGroup) {
        do {
            let name = try store.invite(person.username, to: group)
            inviteMessage = "\(name) was invited. Awaiting acceptance."
            inviteIsError = false
            inviteSearch = ""
        } catch {
            inviteMessage = error.localizedDescription
            inviteIsError = true
        }
    }

    // MARK: - Events

    private func eventsSection(_ group: FitnessGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Events · \(group.events.count)")
                .font(.vybe(16, .semibold))
                .foregroundStyle(VYBEColor.text)
            if group.events.isEmpty {
                Text("No events yet.")
                    .font(.vybe(13))
                    .foregroundStyle(VYBEColor.subtext)
            }
            ForEach(group.events) { event in
                HStack(alignment: .top, spacing: 10) {
                    NavigationLink {
                        EventDetailView(groupID: group.id, eventID: event.id, isCoachView: true)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(event.title)
                                .font(.vybe(14, .semibold))
                                .foregroundStyle(VYBEColor.text)
                            Text("\(event.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())) to \(event.endsAt.formatted(date: .omitted, time: .shortened))")
                                .font(.vybe(12))
                                .foregroundStyle(VYBEColor.subtext)
                            Text("\(event.place) · \(event.goingIDs.count) going")
                                .font(.vybe(12))
                                .foregroundStyle(VYBEColor.subtext)
                            if !event.activities.isEmpty {
                                Text(event.activities.map(\.rawValue).joined(separator: " · "))
                                    .font(.vybe(12, .medium))
                                    .foregroundStyle(VYBEColor.green)
                            }
                            if !event.whatToBring.isEmpty {
                                Label(event.whatToBring, systemImage: "bag.fill")
                                    .font(.vybe(12, .medium))
                                    .foregroundStyle(VYBEColor.green)
                            }
                        }
                        .multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 0)
                    Button {
                        eventToEdit = event
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 16))
                            .foregroundStyle(VYBEColor.green)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Edit event")
                    Button {
                        eventToDelete = event
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 14))
                            .foregroundStyle(VYBEColor.error)
                    }
                }
                .vybeCard()
            }
            OutlineButton(title: "Add Event") { showEvent = true }
        }
    }

    // MARK: - Members

    private func membersSection(_ group: FitnessGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Members · \(group.roster.count) shown")
                .font(.vybe(16, .semibold))
                .foregroundStyle(VYBEColor.text)
            if group.roster.isEmpty {
                Text("No members yet. Invite someone to get started.")
                    .font(.vybe(13))
                    .foregroundStyle(VYBEColor.subtext)
            }
            ForEach(group.roster) { person in
                HStack(spacing: 12) {
                    NavigationLink {
                        VybeGroupRosterProfileView(groupID: group.id, rowID: person.id)
                    } label: {
                        HStack(spacing: 12) {
                            AvatarInitials(name: person.name)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(person.name)
                                    .font(.vybe(14, .semibold))
                                    .foregroundStyle(VYBEColor.text)
                                Text(person.detail)
                                    .font(.vybe(12))
                                    .foregroundStyle(VYBEColor.subtext)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(.plain)
                    Button("Remove") { memberToRemove = person }
                        .font(.vybe(12, .semibold))
                        .buttonStyle(.bordered)
                        .tint(VYBEColor.error)
                }
                .vybeCard()
            }
        }
    }
}

/*
#Preview {
    let store = GroupStore()
    NavigationStack { ManageGroupView(groupID: store.groups[0].id) }
        .environment(store)
}
*/
