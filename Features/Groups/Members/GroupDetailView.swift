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
    /// The event the member just tapped "Going" on. They confirm before it counts.
    @State private var eventToConfirm: GroupEvent?

    var body: some View {
        Group {
            if let group = store.group(withID: groupID) {
                if store.canManage(group) { ManageGroupView(groupID: group.id) }
                else { content(group) }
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

                groupInfo(group)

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
                    GroupExtrasView(group: group, coach: false)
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
        .confirmationDialog("Are you going to \(eventToConfirm?.title ?? "this event")?",
                            isPresented: Binding(get: { eventToConfirm != nil },
                                                 set: { if !$0 { eventToConfirm = nil } }),
                            titleVisibility: .visible) {
            Button("Yes, I'm going") {
                if let event = eventToConfirm { store.toggleGoing(event, in: group) }
                eventToConfirm = nil
            }
            Button("Cancel", role: .cancel) { eventToConfirm = nil }
        } message: {
            Text("We'll remind you 1 hour before it starts.")
        }
    }

    /// When the group meets, what it does, and what to bring.
    @ViewBuilder
    private func groupInfo(_ group: FitnessGroup) -> some View {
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
            OutlineButton(title: "Leave Group", isDestructive: true) { confirmLeave = true }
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

    /// Tap the event for the full details. The Going button sits below so it is not confused with the tap.
    private func eventCard(_ event: GroupEvent, in group: FitnessGroup, status: MembershipStatus) -> some View {
        let isGoing = event.goingIDs.contains(store.currentMemberID)

        return VStack(alignment: .leading, spacing: 10) {
            NavigationLink {
                EventDetailView(groupID: group.id, eventID: event.id)
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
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
                            Text("\(event.date.formatted(date: .omitted, time: .shortened)) to \(event.endsAt.formatted(date: .omitted, time: .shortened))")
                                .font(.vybe(12)).foregroundStyle(VYBEColor.subtext)
                            Text("\(event.place) · \(event.goingIDs.count) going")
                                .font(.vybe(12)).foregroundStyle(VYBEColor.subtext)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12))
                            .foregroundStyle(VYBEColor.subtext)
                    }

                    if !event.details.isEmpty {
                        Text(event.details)
                            .font(.vybe(13))
                            .foregroundStyle(VYBEColor.text)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    if !event.activities.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(event.activities) { activity in Pill(text: activity.rawValue) }
                            }
                        }
                    }
                    if !event.whatToBring.isEmpty { BringChip(text: event.whatToBring) }
                }
            }
            .buttonStyle(.plain)

            if status == .member {
                HStack {
                    Spacer()
                    Button(isGoing ? "Going ✓" : "Going") {
                        if isGoing {
                            store.toggleGoing(event, in: group)   // un-marking needs no confirmation
                        } else {
                            eventToConfirm = event                // marking asks first
                        }
                    }
                    .font(.vybe(12, .semibold))
                    .buttonStyle(.bordered)
                }
            }
        }
        .vybeCard()
    }
}

/*
#Preview {
    let store = GroupStore()
    NavigationStack { GroupDetailView(groupID: store.groups[0].id) }
        .environment(store)
}
*/


struct GroupExtrasView: View {
    @Environment(GroupStore.self) private var store
    let group: FitnessGroup
    let coach: Bool
    @State private var editing: SoloActivity?
    @State private var showEditor = false
    @State private var showGuide = false
    @State private var plan = ""
    @State private var guide = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Group plan & guide").font(.headline)
            if !group.location.isEmpty { Text(group.location) }
            Text("Weekly plan").font(.subheadline.bold())
            Text(group.plan.isEmpty ? "No plan yet" : group.plan)
            Text("Workout guide").font(.subheadline.bold())
            Text(group.guide.isEmpty ? "No guide yet" : group.guide)
            if coach {
                Button("Edit plan & guide") { plan = group.plan; guide = group.guide; showGuide = true }
            }
            Text("Individual workouts").font(.headline)
            ForEach(group.soloActivities) { activity in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(activity.title).font(.subheadline.bold())
                        Spacer()
                        Pill(text: activity.required ? "Required" : "Optional")
                    }
                    Text(activity.instructions).font(.subheadline)
                    if let date = activity.deadline { Text("Due: \(date.formatted(date: .abbreviated, time: .omitted))").font(.caption) }
                    if coach {
                        HStack {
                            Button("Edit") { editing = activity; showEditor = true }
                            Spacer()
                            Button("Remove", role: .destructive) { store.removeWorkout(activity, from: group) }
                        }.buttonStyle(.borderless)
                    } else {
                        Button { store.toggleActivity(activity, in: group) } label: {
                            Label(activity.completedIDs.contains(store.currentMemberID) ? "Completed" : "Mark complete", systemImage: activity.completedIDs.contains(store.currentMemberID) ? "checkmark.circle.fill" : "circle")
                        }.disabled(store.status(of: group) != .member)
                    }
                }.padding(.vertical, 6)
                Divider()
            }
            if coach { Button("Add workout") { editing = nil; showEditor = true } }
        }.vybeCard()
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                GroupWorkoutEditor(existing: editing) { activity in store.saveWorkout(activity, to: group) }
            }
        }
        .sheet(isPresented: $showGuide) {
            NavigationStack {
                Form {
                    Section("Weekly plan") { TextEditor(text: $plan).frame(minHeight: 120) }
                    Section("Workout guide") { TextEditor(text: $guide).frame(minHeight: 120) }
                    Button("Save") { store.updateGuide(group, plan: plan, guide: guide); showGuide = false }
                }.navigationTitle("Edit group guide")
            }
        }
    }
}

struct GroupWorkoutEditor: View {
    @Environment(GroupStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let existing: SoloActivity?
    let onSave: (SoloActivity) -> Void
    @State private var mode = "Library"
    @State private var title = ""
    @State private var instructions = ""
    @State private var required = true
    @State private var hasDeadline = false
    @State private var deadline = Date.now
    @State private var search = ""
    var body: some View {
        Form {
            if existing == nil {
                Picker("Source", selection: $mode) { Text("Library").tag("Library"); Text("New workout").tag("New") }.pickerStyle(.segmented)
                if mode == "Library" {
                    TextField("Search workouts", text: $search)
                    ForEach(store.workoutLibrary.filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) }) { item in
                        Button { title = item.title; instructions = item.instructions; required = item.required } label: {
                            VStack(alignment: .leading) { Text(item.title).bold(); Text(item.instructions).font(.caption) }
                        }
                    }
                }
            }
            Section("Workout details") {
                TextField("Workout name", text: $title)
                TextField("Sets, reps, duration, rest and technique", text: $instructions, axis: .vertical)
                Toggle("Required", isOn: $required)
                Toggle("Set deadline", isOn: $hasDeadline)
                if hasDeadline { DatePicker("Due date", selection: $deadline, displayedComponents: .date) }
            }
            Button("Save workout") {
                var item = existing ?? SoloActivity(title: title, required: required)
                item.title = title.trimmed; item.instructions = instructions.trimmed; item.required = required
                item.deadline = hasDeadline ? deadline : nil
                onSave(item); dismiss()
            }.disabled(title.trimmed.isEmpty || instructions.trimmed.isEmpty)
        }.navigationTitle(existing == nil ? "Add workout" : "Edit workout")
        .onAppear {
            if let existing { title = existing.title; instructions = existing.instructions; required = existing.required; hasDeadline = existing.deadline != nil; deadline = existing.deadline ?? .now }
        }
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
    }
}
