import SwiftUI

/// Member: read the coach's feedback and reply with a short message (Feature 8).
/// "alex" is the sample member id until Feature 1 provides the logged-in member.
struct MemberFeedbackView: View {
    @Environment(CoachStore.self) private var store
    let memberID: String
    @Environment(GroupStore.self) private var groups
    @State private var coach = ""
    @State private var topics: Set<String> = []
    @State private var sent = false
    @State private var sending = false
    @State private var requestError: String?

    var body: some View {
        let history = store.feedback(for: memberID)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Messages from your coach. Reply with a short message.")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)

                VStack(alignment: .leading) {
                    Text("Request feedback").font(.headline)
                    Picker("Coach", selection: $coach) {
                        Text("Select coach").tag("")
                        ForEach(groups.registeredCoaches) { person in
                            Text(person.name).tag(person.id)
                        }
                    }
                    ForEach(["Workout technique", "Training plan", "Progress", "Recovery", "Nutrition recommendations"], id: \.self) { topic in
                        Toggle(topic, isOn: Binding(get: { topics.contains(topic) }, set: { value in
                            if value { topics.insert(topic) } else { topics.remove(topic) }
                        }))
                    }
                    PrimaryButton(title: "Send request", isEnabled: !sending && !topics.isEmpty && groups.registeredCoaches.contains { $0.id == coach }) {
                        sending = true; sent = false; requestError = nil
                        Task {
                            defer { sending = false }
                            do { try await store.requestFeedback(memberID: memberID, coachID: coach, topics: topics.sorted()); topics.removeAll(); sent = true }
                            catch { requestError = error.localizedDescription }
                        }
                    }
                    if sending { ProgressView() }
                    if sent { Text("Request sent") }
                    if let requestError { Text(requestError).foregroundStyle(.red) }
                }.vybeCard()
                ForEach(store.feedbackRequests.filter { $0.memberID == memberID }.reversed()) { request in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(groups.registeredCoaches.first { $0.id == request.coachID }?.name ?? request.coachID).font(.headline)
                        Text(request.topics.joined(separator: ", "))
                        Text(request.completedAt == nil ? "Pending" : "Completed").foregroundStyle(VYBEColor.green)
                    }.vybeCard()
                }
                if history.isEmpty {
                    ContentUnavailableView("No feedback yet", systemImage: "text.bubble",
                                           description: Text("Your coach's feedback will appear here."))
                } else {
                    ForEach(history) { item in
                        FeedbackCard(feedback: item)
                    }
                }
            }
            .padding(VYBELayout.screenMargin)
        }
        .vybeScreen()
        .navigationTitle("Coach Feedback")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct FeedbackCard: View {
    @Environment(CoachStore.self) private var store
    let feedback: Feedback

    @State private var replyText = ""
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(feedback.text)
                .font(.vybe(14))
                .foregroundStyle(VYBEColor.text)
            Text(feedback.createdAt.formatted(.relative(presentation: .named)))
                .font(.vybe(11))
                .foregroundStyle(VYBEColor.subtext)

            ForEach(feedback.replies) { reply in
                Text("\(reply.fromCoach ? "Coach" : "You"): \(reply.text)")
                    .font(.vybe(13))
                    .foregroundStyle(VYBEColor.green)
            }

            HStack(spacing: 8) {
                TextField("Reply (200 max)", text: $replyText)
                    .font(.vybe(14))
                    .padding(.horizontal, 12)
                    .frame(height: VYBELayout.fieldHeight)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: VYBELayout.cornerField))
                    .overlay(RoundedRectangle(cornerRadius: VYBELayout.cornerField)
                        .stroke(errorMessage == nil ? VYBEColor.border : VYBEColor.error, lineWidth: 1))
                Button {
                    send()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(Color.white)
                        .frame(width: VYBELayout.fieldHeight, height: VYBELayout.fieldHeight)
                        .background(VYBEColor.green, in: RoundedRectangle(cornerRadius: VYBELayout.cornerField))
                }
            }
            FieldError(message: errorMessage)
        }
        .vybeCard()
    }

    private func send() {
        do {
            try store.reply(to: feedback.id, text: replyText, fromCoach: false)
            replyText = ""
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/*
#Preview {
    NavigationStack { MemberFeedbackView(memberID: "sarah") }
        .environment(CoachStore())
}
*/
