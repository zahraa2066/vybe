import SwiftUI

/// In-app notices (new events, requests, invites, plans, feedback).
/// Stand-in for Feature 1's notification list. "To" shows who each notice is for.
struct NoticesView: View {
    @Environment(GroupStore.self) private var store
    @Environment(CoachStore.self) private var coachStore

    var body: some View {
        let center = store.notices

        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(store.invitations.filter { $0.person.id == store.currentMemberID }) { invite in
                    VStack(alignment: .leading) {
                        Text("Invitation: \(store.group(withID: invite.groupID)?.name ?? "Group")")
                        HStack {
                            Button("Accept") { store.respond(to: invite, accept: true) }
                            Button("Decline", role: .destructive) { store.respond(to: invite, accept: false) }
                        }
                    }.vybeCard()
                }
                if center.notices.isEmpty {
                    ContentUnavailableView("You're all caught up.", systemImage: "bell",
                                           description: Text("New events and updates will appear here."))
                } else {
                    ForEach(center.notices) { notice in
                        HStack(alignment: .top, spacing: 10) {
                            Circle()
                                .fill(notice.isRead ? Color.clear : VYBEColor.green)
                                .frame(width: 8, height: 8)
                                .padding(.top, 6)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(notice.title)
                                    .font(.vybe(14, .semibold))
                                    .foregroundStyle(VYBEColor.text)
                                Text(notice.body)
                                    .font(.vybe(13))
                                    .foregroundStyle(VYBEColor.subtext)
                                Text("To: \(notice.recipient) · \(notice.createdAt.formatted(.relative(presentation: .named)))")
                                    .font(.vybe(11))
                                    .foregroundStyle(VYBEColor.subtext)
                            }
                            if let requestID = notice.feedbackRequestID,
                               let request = coachStore.feedbackRequests.first(where: { $0.id == requestID }),
                               request.coachID == store.currentCoachID, store.isCoach {
                                NavigationLink { FeedbackRequestsView() } label: { Image(systemName: "chevron.right") }
                            } else if !store.isCoach, let memberID = notice.feedbackMemberID {
                                NavigationLink { MemberFeedbackView(memberID: memberID) } label: { Image(systemName: "chevron.right") }
                            } else if let id = notice.groupID {
                                if let eventID = notice.eventID {
                                    NavigationLink { EventDetailView(groupID: id, eventID: eventID) } label: { Image(systemName: "chevron.right") }
                                } else {
                                    NavigationLink { GroupDetailView(groupID: id) } label: { Image(systemName: "chevron.right") }
                                }
                            }
                            Spacer(minLength: 0)
                            Button {
                                center.delete(notice.id)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 13))
                                    .foregroundStyle(VYBEColor.error)
                            }
                        }
                        .vybeCard()
                    }
                }
            }
            .padding(VYBELayout.screenMargin)
        }
        .vybeScreen()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Delete all", role: .destructive) { center.deleteAll() } }
        .onDisappear { center.markAllRead() }
    }
}

/* #Preview {
    let store = GroupStore()
    store.notices.add("New event in Weekend Run Club", "Sunrise 5K · Sat, 2 Jan, 6:30 AM", to: "Members of Weekend Run Club")
    NavigationStack { NoticesView() }
        .environment(store)
}
*/
