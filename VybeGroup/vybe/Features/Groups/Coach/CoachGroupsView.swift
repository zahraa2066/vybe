import SwiftUI

/// Coach: the groups I lead, with a button to create a new one.
struct CoachGroupsView: View {
    @Environment(GroupStore.self) private var store
    @State private var showCreate = false

    var body: some View {
        let mine = store.groups(ledBy: store.currentCoachID)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(mine.count) groups · Groups you lead")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)

                if mine.isEmpty {
                    ContentUnavailableView("No groups yet", systemImage: "person.3",
                                           description: Text("Create your first group to get started."))
                } else {
                    ForEach(mine) { group in
                        NavigationLink {
                            ManageGroupView(groupID: group.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(group.name)
                                        .font(.vybe(16, .semibold))
                                        .foregroundStyle(VYBEColor.text)
                                    Spacer()
                                    Pill(text: group.type.rawValue)
                                }
                                Text(group.interestText)
                                    .font(.vybe(12, .medium))
                                    .foregroundStyle(VYBEColor.green)
                                Text(group.description)
                                    .font(.vybe(13))
                                    .foregroundStyle(VYBEColor.subtext)
                                Text("\(group.memberCount) members · \(group.events.count) events")
                                    .font(.vybe(12))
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
        .vybeScreen()
        .navigationTitle("My Groups")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showCreate = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showCreate) {
            NavigationStack { CreateGroupView() }
        }
    }
}

#Preview {
    NavigationStack { CoachGroupsView() }
        .environment(GroupStore())
}
