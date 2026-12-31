import SwiftUI

/// Coach: create a public or private group, with what it does, what to bring and when it meets.
struct CreateGroupView: View {
    @Environment(GroupStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var about = ""
    @State private var chosen: Set<Interest> = []
    @State private var type: GroupType = .publicGroup
    @State private var activities: Set<EventActivity> = []
    @State private var whatToBring = ""
    @State private var meetingDate = Date.now
    @State private var location = ""
    @State private var guide = ""
    @State private var plan = ""
    @State private var showWorkout = false
    @State private var editingWorkout: SoloActivity?
    @State private var instructions = ""
    @State private var required = true
    @State private var tasks: [SoloActivity] = []
    @State private var createdID: UUID?
    @State private var showEvent = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VYBETextField(label: "Group name", placeholder: "For example Sunrise Runners", text: $name)
                VYBETextArea(label: "Description", placeholder: "What is this group about?",
                             text: $about, limit: 200)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Interests")
                        .font(.vybe(14, .medium))
                        .foregroundStyle(VYBEColor.text)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Interest.allCases) { item in
                                FilterChip(title: item.rawValue, isSelected: chosen.contains(item)) {
                                    if chosen.contains(item) { chosen.remove(item) } else { chosen.insert(item) }
                                }
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Who can join?")
                        .font(.vybe(14, .medium))
                        .foregroundStyle(VYBEColor.text)
                    HStack(spacing: 8) {
                        FilterChip(title: "Public · anyone", isSelected: type == .publicGroup) { type = .publicGroup }
                        FilterChip(title: "Private · by request", isSelected: type == .privateGroup) { type = .privateGroup }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Activities the group does")
                        .font(.vybe(14, .medium))
                        .foregroundStyle(VYBEColor.text)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(EventActivity.allCases) { item in
                                FilterChip(title: item.rawValue, isSelected: activities.contains(item)) {
                                    if activities.contains(item) { activities.remove(item) } else { activities.insert(item) }
                                }
                            }
                        }
                    }
                }

                DatePicker("Meeting date and time", selection: $meetingDate, in: Date.now...)
                VYBETextField(label: "Location", placeholder: "Address, landmark or map link", text: $location)
                VYBETextArea(label: "Group guide", placeholder: "Instructions", text: $guide, limit: 500)
                VYBETextArea(label: "Group plan", placeholder: "Weekly plan", text: $plan, limit: 500)
                Button("Add workout from library or create new") { editingWorkout = nil; showWorkout = true }
                ForEach(tasks) { item in
                    VStack(alignment: .leading) {
                        Text(item.title).bold()
                        Text(item.instructions).font(.caption)
                        Text(item.required ? "Required" : "Optional").font(.caption)
                        HStack {
                            Button("Edit") { editingWorkout = item; showWorkout = true }
                            Button("Remove", role: .destructive) { tasks.removeAll { $0.id == item.id } }
                        }
                    }
                }
                VYBETextField(label: "What to bring", placeholder: "For example water bottle, towel, yoga mat",
                              text: $whatToBring)

                FieldError(message: errorMessage)
                if createdID == nil {
                    PrimaryButton(title: "Create Group") { create() }
                } else {
                    PrimaryButton(title: "Add event") { showEvent = true }
                    OutlineButton(title: "Done") { dismiss() }
                }
            }
            .padding(VYBELayout.screenMargin)
        }
        .vybeScreen()
        .sheet(isPresented: $showEvent) {
            if let id = createdID { NavigationStack { CreateEventView(groupID: id) } }
        }
        .sheet(isPresented: $showWorkout) {
            NavigationStack {
                GroupWorkoutEditor(existing: editingWorkout) { item in
                    if let i = tasks.firstIndex(where: { $0.id == item.id }) { tasks[i] = item }
                    else { tasks.append(item) }
                }
            }
        }
        .navigationTitle("New Group")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func create() {
        // Keep the choices in the same order as the chips.
        let interests = Interest.allCases.filter { chosen.contains($0) }
        let chosenActivities = EventActivity.allCases.filter { activities.contains($0) }
        do {
            try store.createGroup(name: name, description: about, interests: interests, type: type,
                                  activities: chosenActivities, whatToBring: whatToBring,
                                  meetingSchedule: meetingDate.formatted(), meetingDate: meetingDate, location: location, guide: guide, plan: plan, soloActivities: tasks)
            createdID = store.groups.last?.id
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/*
#Preview {
    NavigationStack { CreateGroupView() }
        .environment(GroupStore())
}
*/
