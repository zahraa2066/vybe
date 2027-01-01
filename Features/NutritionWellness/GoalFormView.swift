//
//  GoalFormView.swift
//  MyApp
//
//  Created by BP-36-201-13 on 05/12/2026.
//
import SwiftUI

struct GoalFormView: View {
    @ObservedObject var vm: WellnessViewModel
    let editingGoal: WellnessGoal?
    @Environment(\.dismiss) private var dismiss
    
    @State private var name: String = ""
    @State private var category: GoalCategory = .wellness
    @State private var targetValue: String = ""
    @State private var unit: String = ""
    @State private var frequency: GoalFrequency = .daily
    @State private var reminderTime: Date = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var showDeleteConfirm = false
    
    var isEditing: Bool { editingGoal != nil }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isEditing ? "Edit Goal" : "Create Goal")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.vybePrimary)
                    Text(isEditing ? "Make your daily target work for you." : "Build one small habit at a time.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                FormFieldBox(title: "Goal name") {
                    TextField("Daily stretching", text: $name)
                }
                
                FormFieldBox(title: "Category") {
                    Picker("Category", selection: $category) {
                        ForEach(GoalCategory.allCases, id: \.self) { cat in
                            Text(cat.rawValue).tag(cat)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                FormFieldBox(title: "Target & unit") {
                    HStack {
                        TextField("10", text: $targetValue)
                            .keyboardType(.decimalPad)
                            .frame(width: 80)
                        Divider()
                        TextField("minutes", text: $unit)
                    }
                }
                
                FormFieldBox(title: "Frequency") {
                    Picker("Frequency", selection: $frequency) {
                        ForEach(GoalFrequency.allCases, id: \.self) { freq in
                            Text(freq.rawValue).tag(freq)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                FormFieldBox(title: "Reminder") {
                    HStack {
                        DatePicker("", selection: $reminderTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                        Text("· \(frequency.shortLabel)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                }
                
                if let goal = editingGoal {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Today · \(Int(goal.currentProgress).formatted()) of \(Int(goal.target).formatted()) \(goal.unit)")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        ProgressBarView(progress: goal.progressRatio)
                        Text("Your history stays saved when you edit a goal.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.vybeCard)
                    .cornerRadius(14)
                }
                
                if let error = vm.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                }
                
                Button(action: handleSave) {
                    Text(isEditing ? "Save Goal" : "Create Goal")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.vybePrimary)
                        .cornerRadius(14)
                }
                .padding(.top, 6)
                
                if isEditing {
                    Button(role: .destructive, action: { showDeleteConfirm = true }) {
                        Text("Delete Goal")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                }
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                        .foregroundColor(.vybePrimary)
                }
            }
        }
        .onAppear {
            vm.errorMessage = nil
            if let goal = editingGoal {
                name = goal.name
                category = goal.category
                targetValue = String(format: "%.0f", goal.target)
                unit = goal.unit
                frequency = goal.frequency
                reminderTime = goal.reminderTime
            }
        }
        .confirmationDialog("Delete this goal?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let goal = editingGoal {
                    vm.deleteGoal(goal)
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
    
    private func handleSave() {
        let numericTarget = Double(targetValue) ?? 0
        let cleanUnit = unit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "times" : unit
        
        if var existing = editingGoal {
            existing.name = name
            existing.category = category
            existing.target = numericTarget
            existing.unit = cleanUnit
            existing.frequency = frequency
            existing.reminderTime = reminderTime
            if vm.updateGoal(existing) {
                dismiss()
            }
        } else {
            if vm.createGoal(name: name, category: category, target: numericTarget, unit: cleanUnit, frequency: frequency, reminderTime: reminderTime) {
                dismiss()
            }
        }
    }
}
