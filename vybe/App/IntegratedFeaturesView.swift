import SwiftUI

struct IntegratedFeaturesView: View {
    @EnvironmentObject private var account: AccountStore
    @StateObject private var workouts = WorkoutStore()
    @StateObject private var wellness = WellnessViewModel()
    @StateObject private var social = Store()
    @Environment(GroupStore.self) private var groups
    @Environment(CoachStore.self) private var coaching
    @State private var search = ""
    private func matches(_ name: String) -> Bool {
        search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name.localizedCaseInsensitiveContains(search.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    @ViewBuilder private func feature<Destination: View>(_ name: String, @ViewBuilder destination: () -> Destination) -> some View {
        if matches(name) { NavigationLink(name, destination: destination) }
    }
    var body: some View {
        NavigationStack {
            List {
                Section("Activity") {
                    feature("Workouts") { WorkoutDashboardView(store: workouts) }
                    feature("Running") { RunRecordingView(workoutStore: workouts) }
                    feature("AI Workout") { PoseHome() }
                }
                Section("Nutrition and wellness") {
                    feature("Nutrition") { NutritionRootView() }
                    feature("Daily wellness") { DailyWellnessView(vm: wellness) }
                    feature("Progress") { WellnessProgressView(vm: wellness) }
                    feature("Goals") { MyGoalsView(vm: wellness) }
                }
                Section("Community") {
                    feature("Community & Reporting") { CommunityScreen().navigationTitle("Community & Reporting") }
                    feature("Feed") { Feed() }
                    feature("Friends") { Friends() }
                    feature("Challenges") { Challenges() }
                    feature("Browse groups") { BrowseGroupsView() }
                    if account.activeRole != .coach {
                        feature("My feedback") { MemberFeedbackView(memberID: account.profile.email) }
                        feature("My training plans") {
                            List {
                                ForEach(coaching.assignedPlans(for: account.profile.email)) { item in
                                    Section(item.plan.name) {
                                        ForEach(item.plan.workouts, id: \.self) { Text($0) }
                                        if !item.assignment.note.isEmpty { Text(item.assignment.note).foregroundStyle(.secondary) }
                                    }
                                }
                            }.navigationTitle("My training plans")
                        }
                    }
                }
                if account.activeRole == .coach { Section("Coaching") {
                    feature("Manage groups") { CoachGroupsView() }
                    feature("Members") { AllMembersView() }
                    feature("Join requests") { JoinRequestsView() }
                    feature("Feedback requests") { FeedbackRequestsView() }
                        if !coaching.feedbackRequests.filter({ $0.completedAt == nil }).isEmpty { Text("Pending feedback: \(coaching.feedbackRequests.filter { $0.completedAt == nil }.count)").font(.caption) }
                } }
            }.navigationTitle("Features").searchable(text: $search, prompt: "Search features")
        }
        .environmentObject(social)
        .tint(VYBEColor.green)
    }
}
