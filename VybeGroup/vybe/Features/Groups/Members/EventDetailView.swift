import SwiftUI

/// A clear box for "what to bring", with an icon. Used on event and group screens.
struct BringChip: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "bag.fill")
                .font(.system(size: 18))
                .foregroundStyle(VYBEColor.green)
            VStack(alignment: .leading, spacing: 2) {
                Text("What to bring")
                    .font(.vybe(11, .semibold))
                    .foregroundStyle(VYBEColor.green)
                Text(text)
                    .font(.vybe(14, .medium))
                    .foregroundStyle(VYBEColor.text)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VYBEColor.pendingTint, in: RoundedRectangle(cornerRadius: 12))
    }
}

/// Everything about one event: when it starts and ends, what it includes, the timeline and what to bring.
struct EventDetailView: View {
    @Environment(GroupStore.self) private var store
    let groupID: UUID
    let eventID: UUID
    /// The coach looks at the event without the "I'm going" button.
    var isCoachView = false

    @State private var confirmGoing = false

    var body: some View {
        Group {
            if let group = store.group(withID: groupID),
               let event = group.events.first(where: { $0.id == eventID }) {
                content(group, event)
            } else {
                ContentUnavailableView("This event is no longer available", systemImage: "calendar")
            }
        }
        .vybeScreen()
        .navigationTitle("Event")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ group: FitnessGroup, _ event: GroupEvent) -> some View {
        let status = store.status(of: group)
        let isGoing = event.goingIDs.contains(store.currentMemberID)

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(group.name.uppercased())
                    .font(.vybe(11, .semibold))
                    .foregroundStyle(VYBEColor.subtext)
                Text(event.title)
                    .font(.vybe(24, .bold))
                    .foregroundStyle(VYBEColor.green)

                // When it starts and ends
                VStack(alignment: .leading, spacing: 10) {
                    infoRow("clock", "Starts", event.date.formatted(date: .complete, time: .shortened))
                    infoRow("clock.badge.checkmark", "Ends", endText(event))
                    infoRow("mappin.and.ellipse", "Place", event.place)
                    infoRow("person.2", "Going", "\(event.goingIDs.count) members")
                }
                .vybeCard()

                // About, with a plain sentence about what it includes
                VStack(alignment: .leading, spacing: 8) {
                    Text("About this event")
                        .font(.vybe(16, .semibold))
                        .foregroundStyle(VYBEColor.text)
                    Text(event.details.isEmpty ? "The coach hasn't added a description yet." : event.details)
                        .font(.vybe(14))
                        .foregroundStyle(VYBEColor.text)
                    if !event.activities.isEmpty {
                        Text(includesSentence(event))
                            .font(.vybe(14, .medium))
                            .foregroundStyle(VYBEColor.green)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(event.activities) { activity in Pill(text: activity.rawValue) }
                            }
                        }
                    }
                }

                // Time by time
                if !event.schedule.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Schedule")
                            .font(.vybe(16, .semibold))
                            .foregroundStyle(VYBEColor.text)
                        ForEach(event.schedule) { part in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(part.start.formatted(date: .omitted, time: .shortened)) to \(part.end.formatted(date: .omitted, time: .shortened))")
                                    .font(.vybe(12, .semibold))
                                    .foregroundStyle(VYBEColor.green)
                                    .frame(width: 92, alignment: .leading)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(part.activity.rawValue)
                                        .font(.vybe(14, .semibold))
                                        .foregroundStyle(VYBEColor.text)
                                    if !part.note.isEmpty {
                                        Text(part.note)
                                            .font(.vybe(13))
                                            .foregroundStyle(VYBEColor.subtext)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .vybeCard()
                        }
                    }
                }

                if !event.whatToBring.isEmpty { BringChip(text: event.whatToBring) }

                if !isCoachView {
                    if status == .member {
                        if isGoing {
                            OutlineButton(title: "You're going ✓  Tap to cancel") {
                                store.toggleGoing(event, in: group)
                            }
                        } else {
                            PrimaryButton(title: "I'm going") { confirmGoing = true }
                        }
                    } else {
                        Text("Join this group to mark yourself as going.")
                            .font(.vybe(13))
                            .foregroundStyle(VYBEColor.subtext)
                    }
                }
            }
            .padding(VYBELayout.screenMargin)
        }
        .confirmationDialog("Are you going to \(event.title)?", isPresented: $confirmGoing,
                            titleVisibility: .visible) {
            Button("Yes, I'm going") { store.toggleGoing(event, in: group) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("We'll remind you 1 hour before it starts.")
        }
    }

    private func infoRow(_ icon: String, _ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(VYBEColor.green)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.vybe(11, .semibold))
                    .foregroundStyle(VYBEColor.subtext)
                Text(value)
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.text)
            }
            Spacer(minLength: 0)
        }
    }

    /// For example "This event includes warm-up, cardio, and social."
    private func includesSentence(_ event: GroupEvent) -> String {
        let names: [String] = event.activities.map { $0.rawValue.lowercased() }
        return "This event includes \(names.formatted(.list(type: .and)))."
    }

    /// Shows only the time when it ends on the same day it starts.
    private func endText(_ event: GroupEvent) -> String {
        if Calendar.current.isDate(event.date, inSameDayAs: event.endsAt) {
            return event.endsAt.formatted(date: .omitted, time: .shortened)
        }
        return event.endsAt.formatted(date: .complete, time: .shortened)
    }
}

#Preview {
    let store = GroupStore()
    let group = store.groups[0]
    NavigationStack { EventDetailView(groupID: group.id, eventID: group.events[0].id) }
        .environment(store)
}
