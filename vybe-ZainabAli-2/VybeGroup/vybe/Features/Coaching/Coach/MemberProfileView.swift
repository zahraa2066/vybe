import SwiftUI

/// Figma "46 — Member Profile" (coach view).
struct MemberProfileView: View {
    @Environment(CoachStore.self) private var store
    @State private var showPlans = false
    let memberID: String

    var body: some View {
        if let member = store.members.first(where: { $0.id == memberID }) {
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

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Current training plan")
                            .font(.vybe(12))
                            .foregroundStyle(VYBEColor.subtext)
                        Text(member.planName ?? "No plan assigned yet")
                            .font(.vybe(16, .semibold))
                            .foregroundStyle(VYBEColor.text)
                    }
                    .vybeCard()

                    PrimaryButton(title: member.planName == nil ? "Assign plan" : "Change plan") {
                        showPlans = true
                    }
                }
                .padding(VYBELayout.screenMargin)
            }
            .vybeScreen()
            .navigationTitle("Member Profile")
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Choose a plan for \(member.name)",
                                isPresented: $showPlans, titleVisibility: .visible) {
                ForEach(CoachStore.availablePlans, id: \.self) { plan in
                    Button(plan) { store.assignPlan(plan, to: member.id) }
                }
                if member.planName != nil {
                    Button("Remove plan", role: .destructive) { store.assignPlan(nil, to: member.id) }
                }
                Button("Cancel", role: .cancel) {}
            }
        } else {
            ContentUnavailableView("Member not found", systemImage: "person.slash")
        }
    }
}

#Preview {
    NavigationStack { MemberProfileView(memberID: "jordan") }
        .environment(CoachStore())
}
