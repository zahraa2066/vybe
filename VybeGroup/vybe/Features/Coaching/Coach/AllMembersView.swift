
import SwiftUI


struct AllMembersView: View {
    @Environment(CoachStore.self) private var store
    @State private var search = ""
    @State private var filter: MemberFilter = .all

    var body: some View {
        let members = store.filteredMembers(search: search, filter: filter)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(store.members.count) members · Your coaching community")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(MemberFilter.allCases) { item in
                            FilterChip(title: item.title, isSelected: filter == item) { filter = item }
                        }
                    }
                }

                if store.members.isEmpty {
                    ContentUnavailableView("No members yet", systemImage: "person.2",
                                           description: Text("Invite someone to get started."))
                } else if members.isEmpty {
                    ContentUnavailableView("No members match", systemImage: "magnifyingglass")
                } else {
                    ForEach(members) { member in
                        NavigationLink {
                            MemberProfileView(memberID: member.id)
                        } label: {
                            MemberRow(member: member, showSummary: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(VYBELayout.screenMargin)
        }
        .vybeScreen()
        .searchable(text: $search, prompt: "Search members")
        .navigationTitle("All Members")
    }
}

/// One member in a list. `showSummary` = "Beginner · 4 workouts this week", otherwise just the level.
struct MemberRow: View {
    let member: CoachMember
    var showSummary = true

    var body: some View {
        HStack(spacing: 12) {
            AvatarInitials(name: member.name)
            VStack(alignment: .leading, spacing: 2) {
                Text(member.name).font(.vybe(14, .semibold)).foregroundStyle(VYBEColor.text)
                Text(showSummary ? member.summary : member.level.rawValue)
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
}
#Preview {
    NavigationStack { AllMembersView() }
        .environment(CoachStore())
}
