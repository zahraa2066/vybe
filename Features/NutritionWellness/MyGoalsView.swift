//
//  MyGoalsView.swift
//  MyApp
//
//  Created by BP-36-201-13 on 05/12/2026.
//
import SwiftUI

struct MyGoalsView: View {
    @ObservedObject var vm: WellnessViewModel
    @State private var selectedCategory: GoalCategory? = nil
    @State private var showCreateGoal = false
    @State private var selectedGoalForEdit: WellnessGoal?
    @State private var goalForCustomEntry: WellnessGoal?
    @State private var customAmountText: String = ""
    
    var filteredGoals: [WellnessGoal] {
        let active = vm.goals.filter { !$0.archived }
        if let cat = selectedCategory {
            return active.filter { $0.category == cat }
        }
        return active
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("My Goals")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.vybePrimary)
                    Text("Little steps. Lasting progress.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        CategoryFilterChip(title: "All", isSelected: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(GoalCategory.allCases, id: \.self) { cat in
                            CategoryFilterChip(title: cat.rawValue, isSelected: selectedCategory == cat) {
                                selectedCategory = cat
                            }
                        }
                    }
                }
                
                Button(action: { showCreateGoal = true }) {
                    Text("Create Goal")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.vybePrimary)
                        .cornerRadius(14)
                }
                
                if filteredGoals.isEmpty {
                    Text("No goals yet. Create your first goal")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                } else {
                    ForEach(filteredGoals) { goal in
                        GoalProgressCard(
                            goal: goal,
                            onEdit: { selectedGoalForEdit = goal },
                            onQuickAdd: { amount in vm.addGoalProgress(goal, amount: amount) },
                            onOpenCustomEntry: {
                                customAmountText = ""
                                goalForCustomEntry = goal
                            }
                        )
                    }
                }
                
                VStack(spacing: 12) {
                    NavigationLink(destination: WellnessProgressView(vm: vm)) {
                        MenuRowCard(icon: "heart", title: "Wellness history", subtitle: "Track your habits over time")
                    }
                    
                    MenuRowCard(icon: "rosette", title: "Achievements", subtitle: "See your badge requirements")
                }
                .padding(.top, 4)
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(isPresented: $showCreateGoal) {
            NavigationStack {
                GoalFormView(vm: vm, editingGoal: nil)
            }
        }
        .sheet(item: $selectedGoalForEdit) { goal in
            NavigationStack {
                GoalFormView(vm: vm, editingGoal: goal)
            }
        }
        .alert("Log Progress", isPresented: Binding(
            get: { goalForCustomEntry != nil },
            set: { if !$0 { goalForCustomEntry = nil } }
        )) {
            TextField("Enter amount", text: $customAmountText)
                #if os(iOS)
                .keyboardType(.decimalPad)
                #endif
            Button("Add") {
                if let goal = goalForCustomEntry, let val = Double(customAmountText), val > 0 {
                    vm.addGoalProgress(goal, amount: val)
                }
                goalForCustomEntry = nil
            }
            Button("Set Total") {
                if let goal = goalForCustomEntry, let val = Double(customAmountText), val >= 0 {
                    vm.setGoalProgress(goal, newValue: val)
                }
                goalForCustomEntry = nil
            }
            Button("Cancel", role: .cancel) {
                goalForCustomEntry = nil
            }
        } message: {
            if let goal = goalForCustomEntry {
                Text("\(goal.name) (\(goal.unit))")
            }
        }
    }
}

private struct CategoryFilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(isSelected ? .white : .vybePrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? Color.vybePrimary : Color.vybeCard)
                .cornerRadius(20)
        }
    }
}

private struct GoalProgressCard: View {
    let goal: WellnessGoal
    let onEdit: () -> Void
    let onQuickAdd: (Double) -> Void
    let onOpenCustomEntry: () -> Void
    
    var quickStep: Double {
        let u = goal.unit.lowercased()
        if u.contains("step") { return 1000 }
        if u.contains("min") { return 5 }
        return 1
    }
    
    var quickLabel: String {
        let intVal = Int(quickStep)
        return "+\(intVal.formatted())"
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button(action: onEdit) {
                    HStack(spacing: 12) {
                        Image(systemName: iconFor(goal))
                            .font(.title2)
                            .foregroundColor(.vybePrimary)
                            .frame(width: 32)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(goal.name)
                                .font(.headline)
                                .foregroundColor(.primary)
                            Text("\(goal.category.rawValue) · \(goal.frequency.shortLabel) · Edit")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                HStack(spacing: 6) {
                    Button(action: { onQuickAdd(quickStep) }) {
                        Text(quickLabel)
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.vybePrimary)
                            .cornerRadius(10)
                    }
                    
                    Button(action: onOpenCustomEntry) {
                        Image(systemName: "square.and.pencil")
                            .font(.subheadline)
                            .foregroundColor(.vybePrimary)
                            .padding(7)
                            .background(Color.vybeInputBg)
                            .cornerRadius(10)
                    }
                }
            }
            
            Text("\(Int(goal.currentProgress).formatted()) / \(Int(goal.target).formatted()) \(goal.unit) · \(goal.percentage)%")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.vybePrimary)
            
            ProgressBarView(progress: goal.progressRatio)
        }
        .padding()
        .background(Color.vybeCard)
        .cornerRadius(16)
    }
    
    private func iconFor(_ goal: WellnessGoal) -> String {
        switch goal.category {
        case .movement:
            return goal.unit.lowercased().contains("workout") ? "dumbbell" : "figure.walk"
        case .nutrition:
            return "cup.and.saucer"
        case .wellness:
            return "target"
        }
    }
}
