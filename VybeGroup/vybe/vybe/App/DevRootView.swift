import SwiftUI

/// TEMPORARY root. Login and roles belong to Feature 1; until that is merged,
/// three tabs let me test my screens.
struct DevRootView: View {
    @State private var groupStore = GroupStore()
    @State private var coachStore = CoachStore()

    var body: some View {
        TabView {
            Tab("Community", systemImage: "person.3") {
                NavigationStack { BrowseGroupsView() }
            }
            Tab("Members", systemImage: "person.2") {
                NavigationStack { AllMembersView() }
            }
            Tab("Requests", systemImage: "tray") {
                NavigationStack { JoinRequestsView() }
            }
            .badge(groupStore.requests(forCoach: groupStore.currentCoachID).count)
        }
        .environment(groupStore)
        .environment(coachStore)
        .tint(VYBEColor.green)
        .preferredColorScheme(.light)
    }
}

#Preview {
    DevRootView()
}
