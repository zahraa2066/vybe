import SwiftUI

/// A member of a group, as seen by other members and by the coach.
/// It only shows what is already shared inside the group: name, level, and this week's activity.
struct GroupMemberProfileView: View {
    @Environment(GroupStore.self) private var store
    let groupID: UUID
    let rowID: UUID

    var body: some View {
        Group {
            if let group = store.group(withID: groupID),
               let person = group.roster.first(where: { $0.id == rowID }) {
                content(group, person)
            } else {
                ContentUnavailableView("Member not found", systemImage: "person.slash")
            }
        }
        .vybeScreen()
        .navigationTitle("Member")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ group: FitnessGroup, _ person: GroupMember) -> some View {
        let progress = min(Double(person.workoutsThisWeek) / Double(max(person.weeklyGoal, 1)), 1)
        let isMe = person.memberID == store.currentMemberID

        return ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 8) {
                    AvatarInitials(name: person.name, size: 88)
                    Text(isMe ? "\(person.name) (you)" : person.name)
                        .font(.vybe(24, .bold))
                        .foregroundStyle(VYBEColor.green)
                    Text(person.detail)
                        .font(.vybe(14))
                        .foregroundStyle(VYBEColor.subtext)
                    Text("Member of \(group.name)")
                        .font(.vybe(13))
                        .foregroundStyle(VYBEColor.subtext)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("This week · \(person.workoutsThisWeek) of \(person.weeklyGoal) workouts")
                        .font(.vybe(14, .medium))
                        .foregroundStyle(VYBEColor.text)
                    ProgressBar(progress: progress)
                }
                .vybeCard()

                VStack(alignment: .leading) {
                    Text("Groups & upcoming events").font(.headline)
                    ForEach(store.groups.filter { $0.roster.contains { $0.memberID == person.memberID } && ($0.type == .publicGroup || $0.id == group.id || store.status(of: $0) == .member) }) { joined in
                        Text(joined.name).font(.headline)
                        ForEach(joined.events.filter { $0.date >= .now }) { event in
                            Text("\(event.title) · \(event.goingIDs.contains(person.memberID) ? "Going" : "Not marked going")")
                        }
                    }
                }.vybeCard()
                HStack(spacing: 10) {
                    StatTile(value: "\(person.workoutsThisWeek)", label: "Workouts")
                    StatTile(value: "\(Int((progress * 100).rounded()))%", label: "Weekly goal")
                }
            }
            .padding(VYBELayout.screenMargin)
        }
    }
}

/*
#Preview {
    let store = GroupStore()
    NavigationStack { GroupMemberProfileView(groupID: store.groups[0].id, rowID: store.groups[0].roster[0].id) }
        .environment(store)
}
*/
