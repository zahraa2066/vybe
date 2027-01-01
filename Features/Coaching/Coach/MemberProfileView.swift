import SwiftUI

/// Figma "46 — Member Profile" (coach view): progress, training plans and feedback.
struct MemberProfileView: View {
    @Environment(CoachStore.self) private var store
    @Environment(GroupStore.self) private var groups
    @State private var showAssign = false
    @State private var showFeedback = false
    @State private var planToRemove: AssignedPlan?
    @State private var feedbackToDelete: UUID?
    let memberID: String

    var body: some View {
        if let member = store.members.first(where: { $0.id == memberID }) {
            let plans = store.assignedPlans(for: member.id)
            let history = store.feedback(for: member.id)

            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 8) {
                        AvatarInitials(name: member.name, size: 88)
                        Text(member.name)
                            .font(.vybe(24, .bold))
                            .foregroundStyle(VYBEColor.green)
                        Text("@\(member.username) · \(member.level.rawValue)")
                            .font(.vybe(14))
                            .foregroundStyle(VYBEColor.subtext)
                        Text("\(member.workoutsThisWeek) workouts · \(member.activeMinutes) active min this week")
                            .font(.vybe(13))
                            .foregroundStyle(VYBEColor.subtext)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Weekly workout goal · \(member.workoutsThisWeek) of \(member.weeklyGoal)")
                            .font(.vybe(14, .medium))
                            .foregroundStyle(VYBEColor.text)
                        ProgressBar(progress: member.goalProgress)
                    }
                    .vybeCard()

                    VStack(alignment: .leading) {
                        Text("Groups & upcoming events").font(.headline)
                        ForEach(groups.groups.filter { $0.coachID == groups.currentCoachID && $0.roster.contains { $0.memberID == "member-" + member.id } }) { group in
                            Text(group.name).font(.headline)
                            ForEach(group.events.filter { $0.date >= .now }) { event in
                                Text("\(event.title) · \(event.goingIDs.contains("member-" + member.id) ? "Going" : "Not marked going")")
                            }
                        }
                        ForEach(store.feedbackRequests.filter { $0.memberID == member.id && $0.coachID == groups.currentCoachID }) { request in
                            Text("Feedback requested: " + request.topics.joined(separator: ", "))
                        }
                    }.vybeCard()
                    plansSection(plans)

                    PrimaryButton(title: plans.isEmpty ? "Assign plans" : "Assign or edit plans") {
                        showAssign = true
                    }
                    OutlineButton(title: "Send feedback") { showFeedback = true }

                    feedbackSection(history)
                }
                .padding(VYBELayout.screenMargin)
            }
            .vybeScreen()
            .navigationTitle("Member Profile")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showAssign) {
                NavigationStack { AssignPlanView(memberID: member.id) }
            }
            .sheet(isPresented: $showFeedback) {
                NavigationStack { SendFeedbackView(memberID: member.id) }
            }
            .confirmationDialog("Remove \(planToRemove?.plan.name ?? "this plan")?",
                                isPresented: Binding(get: { planToRemove != nil },
                                                     set: { if !$0 { planToRemove = nil } }),
                                titleVisibility: .visible) {
                Button("Remove Plan", role: .destructive) {
                    if let item = planToRemove { store.unassign(item.assignment.id) }
                    planToRemove = nil
                }
                Button("Cancel", role: .cancel) { planToRemove = nil }
            }
            .confirmationDialog("Delete this feedback?",
                                isPresented: Binding(get: { feedbackToDelete != nil },
                                                     set: { if !$0 { feedbackToDelete = nil } }),
                                titleVisibility: .visible) {
                Button("Delete Feedback", role: .destructive) {
                    if let id = feedbackToDelete { store.deleteFeedback(id) }
                    feedbackToDelete = nil
                }
                Button("Cancel", role: .cancel) { feedbackToDelete = nil }
            }
        } else {
            ContentUnavailableView("Member not found", systemImage: "person.slash")
        }
    }

    private func plansSection(_ plans: [AssignedPlan]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Training plans · \(plans.count)")
                .font(.vybe(16, .semibold))
                .foregroundStyle(VYBEColor.text)
            if plans.isEmpty {
                Text("No plan assigned yet")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)
                    .vybeCard()
            }
            ForEach(plans) { item in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.plan.name)
                            .font(.vybe(16, .semibold))
                            .foregroundStyle(VYBEColor.text)
                        Text(item.plan.overview)
                            .font(.vybe(12, .medium))
                            .foregroundStyle(VYBEColor.green)
                        if !item.assignment.note.isEmpty {
                            Text("Note: \(item.assignment.note)")
                                .font(.vybe(13))
                                .foregroundStyle(VYBEColor.subtext)
                        }
                    }
                    Spacer(minLength: 0)
                    Button("Remove") { planToRemove = item }
                        .font(.vybe(12, .semibold))
                        .buttonStyle(.bordered)
                        .tint(VYBEColor.error)
                    }
                    DisclosureGroup("Workouts · \(item.plan.workouts.count)") {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(item.plan.workouts.enumerated()), id: \.offset) { entry in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(VYBEColor.green)
                                    Text(entry.element)
                                        .font(.vybe(13))
                                        .foregroundStyle(VYBEColor.text)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                    }
                    .font(.vybe(13, .medium))
                    .tint(VYBEColor.green)
                }
                .vybeCard()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func feedbackSection(_ history: [Feedback]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Feedback sent · \(history.count)")
                .font(.vybe(16, .semibold))
                .foregroundStyle(VYBEColor.text)
            if history.isEmpty {
                Text("No feedback yet. Send the first message.")
                    .font(.vybe(13))
                    .foregroundStyle(VYBEColor.subtext)
            }
            ForEach(history) { item in
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.text)
                            .font(.vybe(14))
                            .foregroundStyle(VYBEColor.text)
                        Text(item.createdAt.formatted(.relative(presentation: .named)))
                            .font(.vybe(11))
                            .foregroundStyle(VYBEColor.subtext)
                        ForEach(item.replies) { reply in
                            Text("\(reply.fromCoach ? "You" : "Member"): \(reply.text)")
                                .font(.vybe(12))
                                .foregroundStyle(VYBEColor.green)
                        }
                    }
                    Spacer(minLength: 0)
                    Button {
                        feedbackToDelete = item.id
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 14))
                            .foregroundStyle(VYBEColor.error)
                    }
                }
                .vybeCard()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/*
#Preview {
    NavigationStack { MemberProfileView(memberID: "sarah") }
        .environment(CoachStore())
}
*/
