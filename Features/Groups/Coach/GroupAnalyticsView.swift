import SwiftUI
import Charts

struct GroupAnalyticsView: View {
    @Environment(GroupStore.self) private var store
    let groupID: UUID
    var body: some View {
        Group {
            if let group = store.group(withID: groupID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(group.name).font(.title2.bold())
                        Text("Individual workout progress · current assignments").font(.caption)
                        HStack {
                            StatTile(value: rate(group.soloActivities, group), label: "All workouts")
                            StatTile(value: rate(group.soloActivities.filter { $0.required }, group), label: "Required")
                            StatTile(value: rate(group.soloActivities.filter { !$0.required }, group), label: "Optional")
                        }
                        Text("Workout completion").font(.headline)
                        ForEach(group.soloActivities) { activity in
                            VStack(alignment: .leading) {
                                Text(activity.title).bold()
                                Text(activity.required ? "Required" : "Optional").font(.caption)
                                ProgressView(value: Double(count(activity, group)), total: Double(max(1, group.roster.count)))
                                Text("\(count(activity, group)) of \(group.roster.count) completed").font(.caption)
                            }.vybeCard()
                        }
                        Text("Member progress").font(.headline)
                        ForEach(group.roster) { member in
                            VStack(alignment: .leading) {
                                Text(member.name).bold()
                                Text("\(group.soloActivities.filter { $0.completedIDs.contains(member.memberID) }.count) / \(group.soloActivities.count) workouts completed")
                                ForEach(group.soloActivities) { activity in
                                    let completed = activity.completedIDs.contains(member.memberID)
                                    HStack {
                                        Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(completed ? Color.green : Color.secondary)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(activity.title)
                                            Text(activity.required ? "Required" : "Optional")
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text(completed ? "Completed" : "Not done")
                                            .foregroundStyle(completed ? Color.green : Color.secondary)
                                    }
                                    .font(.caption)
                                }
                            }.vybeCard()
                        }
                        Text("Event RSVPs (not verified attendance)").font(.headline)
                        ForEach(group.events) { event in
                            HStack { Text(event.title); Spacer(); Text("\(event.goingIDs.count) going") }.vybeCard()
                        }
                        Text("Completed group workouts: \(group.soloActivities.reduce(0) { $0 + count($1, group) })").font(.headline)
                        Text("Completion rates use the listed roster, not a sample member count. No assignments or no members is shown as —.").font(.caption)
                    }.padding(VYBELayout.screenMargin)
                }
            } else { ContentUnavailableView("Group unavailable", systemImage: "person.3") }
        }.vybeScreen().navigationTitle("Group Analytics")
    }
    private func count(_ activity: SoloActivity, _ group: FitnessGroup) -> Int {
        group.roster.filter { activity.completedIDs.contains($0.memberID) }.count
    }
    private func rate(_ activities: [SoloActivity], _ group: FitnessGroup) -> String {
        let total = activities.count * group.roster.count
        guard total > 0 else { return "—" }
        return "\(Int((100 * Double(activities.reduce(0) { $0 + count($1, group) }) / Double(total)).rounded()))%"
    }
}
