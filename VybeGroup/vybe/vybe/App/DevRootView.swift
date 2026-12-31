import SwiftUI

/// TEMPORARY root. Login and roles belong to Feature 1; until that is merged,
/// four tabs let me test my screens.
struct DevRootView: View {
    @State private var groupStore: GroupStore
    @State private var coachStore: CoachStore

    /// One shared notice list, so notices from groups and from the coach screens show together.
    init() {
        let notices = NoticeCenter()
        _groupStore = State(initialValue: GroupStore(notices: notices))
        _coachStore = State(initialValue: CoachStore(notices: notices))
    }

    var body: some View {
        TabView {
            Tab("Community", systemImage: "person.3") {
                NavigationStack { BrowseGroupsView() }
            }
            Tab("My Groups", systemImage: "square.grid.2x2") {
                NavigationStack { CoachGroupsView() }
            }
            Tab("Members", systemImage: "person.2") {
                NavigationStack { AllMembersView() }
            }
            Tab("Feedback", systemImage: "text.bubble") {
                NavigationStack { FeedbackRequestsView() }
            }
            .badge(coachStore.feedbackRequests.filter { $0.coachID == groupStore.currentCoachID && $0.completedAt == nil }.count)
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


// Kept in this existing file so no new Xcode target membership is needed.
struct FeedbackRequestsView: View {
    @Environment(CoachStore.self) private var store
    @Environment(GroupStore.self) private var groups
    var body: some View {
        let requests = store.feedbackRequests.filter { $0.coachID == groups.currentCoachID }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if requests.isEmpty {
                    ContentUnavailableView("No feedback requests", systemImage: "text.bubble")
                }
                ForEach(requests.reversed()) { request in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(store.members.first { $0.id == request.memberID }?.name ?? request.memberID).font(.headline)
                        Text(request.createdAt.formatted(date: .abbreviated, time: .shortened)).font(.caption)
                        Text(request.completedAt == nil ? "Pending" : "Completed").foregroundStyle(VYBEColor.green)
                        ForEach(request.topics, id: \.self) { topic in Text(topic) }
                        if request.completedAt == nil {
                            NavigationLink("Respond to request") {
                                SendFeedbackView(memberID: request.memberID, requestID: request.id)
                            }
                        }
                    }.vybeCard()
                }
            }.padding(VYBELayout.screenMargin)
        }.vybeScreen().navigationTitle("Feedback Requests")
    }
}
