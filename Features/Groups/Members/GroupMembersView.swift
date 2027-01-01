import SwiftUI

/// Who is in a group (members only can open this from Group Detail). Tap a person to see their profile.
struct GroupMembersView: View {
    @Environment(GroupStore.self) private var store
    let groupID: UUID

    var body: some View {
        Group {
            if let group = store.group(withID: groupID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("\(group.name) · \(group.roster.count) shown")
                            .font(.vybe(14))
                            .foregroundStyle(VYBEColor.subtext)

                        if group.roster.isEmpty {
                            ContentUnavailableView("No members to show yet", systemImage: "person.2")
                        } else {
                            ForEach(group.roster) { person in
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
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12))
                                            .foregroundStyle(VYBEColor.subtext)
                                    }
                                    .vybeCard()
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(VYBELayout.screenMargin)
                }
            } else {
                ContentUnavailableView("This group is no longer available", systemImage: "person.3")
            }
        }
        .vybeScreen()
        .navigationTitle("Group Members")
        .navigationBarTitleDisplayMode(.inline)
    }
}
