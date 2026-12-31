import SwiftUI

/// Coach: write feedback for one member (1 to 500 characters).
struct SendFeedbackView: View {
    @Environment(CoachStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let memberID: String
    var requestID: UUID? = nil
    @Environment(GroupStore.self) private var groups

    @State private var text = ""
    @State private var errorMessage: String?

    var body: some View {
        let name = store.members.first(where: { $0.id == memberID })?.name ?? "this member"

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Your message goes to \(name). They can read it in their profile.")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)
                if let requestID, let request = store.feedbackRequests.first(where: { $0.id == requestID }) {
                    Text("Requested topics").font(.headline)
                    ForEach(request.topics, id: \.self) { topic in Text(topic) }
                }
                VYBETextArea(label: "Feedback", placeholder: "What went well? What should they try next?",
                             text: $text, error: errorMessage, limit: 500)
                PrimaryButton(title: "Send Feedback") { send() }
            }
            .padding(VYBELayout.screenMargin)
        }
        .vybeScreen()
        .navigationTitle("Send Feedback")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func send() {
        do {
            if let requestID {
                try store.respondToRequest(requestID, coachID: groups.currentCoachID, text: text)
            } else {
                try store.sendFeedback(text, to: memberID)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

