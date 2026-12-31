import SwiftUI

/// Coach: review the plans in detail, tick one or more that suit the member, add a note, assign.
struct AssignPlanView: View {
    @Environment(CoachStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let memberID: String

    @State private var selected: Set<String> = []
    @State private var note = ""
    @State private var custom: [String: [String]] = [:]
    @State private var newWorkout: [String: String] = [:]
    @State private var errorMessage: String?

    var body: some View {
        let member = store.members.first(where: { $0.id == memberID })

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Select or edit plans for \(member?.name ?? "this member"). You can choose more than one.")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)

                ForEach(store.plans) { plan in
                    planCard(plan)
                }

                VYBETextArea(label: "Note for \(member?.name ?? "the member") (optional)",
                             placeholder: "For example: start light and focus on form.",
                             text: $note, error: errorMessage, limit: 200)

                PrimaryButton(title: selected.isEmpty ? "Save plans"
                                                      : "Save \(selected.count) plan\(selected.count == 1 ? "" : "s")",
                              isEnabled: !selected.isEmpty) { assign() }
            }
            .padding(VYBELayout.screenMargin)
        }
        .vybeScreen()
        .navigationTitle("Assign Plans")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func planCard(_ plan: TrainingPlan) -> some View {
        let alreadyAssigned = store.isAssigned(planID: plan.id, to: memberID)
        let isSelected = selected.contains(plan.id)
        let baseline = store.assignedPlans(for: memberID).first { $0.plan.id == plan.id }?.plan.workouts ?? plan.workouts

        return VStack(alignment: .leading, spacing: 8) {
            Button {
                
                if isSelected {
                    selected.remove(plan.id)
                } else {
                    if custom[plan.id] == nil { custom[plan.id] = baseline }
                    selected.insert(plan.id)
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22))
                        .foregroundStyle(VYBEColor.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(plan.name)
                            .font(.vybe(16, .semibold))
                            .foregroundStyle(VYBEColor.text)
                        Text(plan.overview)
                            .font(.vybe(12, .medium))
                            .foregroundStyle(VYBEColor.green)
                    }
                    Spacer(minLength: 0)
                    if alreadyAssigned { Pill(text: "Assigned · editable") }
                }
            }
            .buttonStyle(.plain)

            Text(plan.summary)
                .font(.vybe(13))
                .foregroundStyle(VYBEColor.subtext)

            DisclosureGroup("Workouts in this plan") {
                VStack(alignment: .leading, spacing: 6) {
                    let available = Array(Set(store.workoutLibrary + baseline + (custom[plan.id] ?? []))).sorted()
                    let current = custom[plan.id] ?? baseline
                    let allChecked = !available.isEmpty && available.allSatisfy { current.contains($0) }
                    Button(allChecked ? "Deselect all workouts" : "Select all workouts") {
                        custom[plan.id] = allChecked ? [] : available
                        selected.insert(plan.id)
                    }
                    .buttonStyle(.borderless)
                    ForEach(available, id: \.self) { line in
                        Toggle(line, isOn: Binding(get: { (custom[plan.id] ?? baseline).contains(line) }, set: { enabled in
                            var items = custom[plan.id] ?? baseline
                            if enabled { if !items.contains(line) { items.append(line) } } else { items.removeAll { $0 == line } }
                            custom[plan.id] = items; selected.insert(plan.id)
                        })).font(.vybe(12))
                    }
                    TextField("Custom workout", text: Binding(get: { newWorkout[plan.id] ?? "" }, set: { newWorkout[plan.id] = $0 }))
                    Button("Add workout") {
                        let value = (newWorkout[plan.id] ?? "").trimmed
                        guard !value.isEmpty else { return }
                        var items = custom[plan.id] ?? baseline
                        if !items.contains(value) { items.append(value) }
                        custom[plan.id] = items; selected.insert(plan.id); newWorkout[plan.id] = ""
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
            }
            .font(.vybe(13, .medium))
            .tint(VYBEColor.green)
        }
        .vybeCard()
        .overlay(RoundedRectangle(cornerRadius: VYBELayout.cornerCard)
            .stroke(isSelected ? VYBEColor.green : Color.clear, lineWidth: 2))
    }

    private func assign() {
        do {
            try store.assign(planIDs: selected, to: memberID, note: note, customWorkouts: custom)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/*
#Preview {
    NavigationStack { AssignPlanView(memberID: "jordan") }
        .environment(CoachStore())
}
*/
