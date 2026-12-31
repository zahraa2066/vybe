//
//  NutritionAdvisorViews.swift
//  MyApp
//
//  Feature 5: Advisor screens - dashboard, member guidance and meal plan builder.
//
import SwiftUI

// MARK: - Advisor Dashboard

struct NutriAdvisorDashboardView: View {
    @EnvironmentObject private var store: NutritionStore
    @StateObject private var guardian = SaveGuard()

    @State private var planToUnpublish: MealPlan?
    @State private var showUnpublishConfirm = false

    private var members: [AdvisorLink] { store.assignedMembers(for: store.currentAdvisorId) }
    private var requests: [AdvisorLink] { store.pendingRequests(for: store.currentAdvisorId) }
    private var myPlans: [MealPlan] { store.plans(by: store.currentAdvisorId) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !store.isOnline {
                    NutriOfflineBanner()
                }

                NutriHeader(title: "Advisor Dashboard", subtitle: "Wellness and nutrition overview")

                Menu {
                    Picker("Signed in as", selection: $store.currentAdvisorId) {
                        ForEach(store.advisors) { advisor in
                            Text(advisor.name).tag(advisor.id)
                        }
                    }
                } label: {
                    Label("Signed in as \(store.currentAdvisor.name)", systemImage: "person.crop.circle")
                        .font(.footnote)
                        .fontWeight(.semibold)
                        .foregroundColor(.vybePrimary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Label("Member Wellness", systemImage: "heart.text.square")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text("Review member nutrition and publish meal plans.")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.9))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color.vybePrimary)
                .cornerRadius(18)

                if !requests.isEmpty {
                    NutriSectionTitle("Member requests")
                    ForEach(requests) { request in
                        requestCard(request)
                    }
                }

                NutriSectionTitle("Members to Review")
                if members.isEmpty {
                    Text("No members yet.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(Color.vybeCard)
                        .cornerRadius(16)
                } else {
                    ForEach(members) { link in
                        NavigationLink {
                            NutriMemberGuidanceView(link: link)
                        } label: {
                            MenuRowCard(icon: "person", title: link.memberName, subtitle: link.focusArea.rawValue)
                        }
                        .buttonStyle(.plain)
                    }
                }

                NutriSectionTitle("Meal Plans")
                if myPlans.isEmpty {
                    Text("You haven’t created a meal plan yet.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(myPlans) { plan in
                        planCard(plan)
                    }
                }

                NavigationLink {
                    NutriPlanBuilderView(editing: nil, memberId: nil)
                } label: {
                    Text("Create Meal Plan")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.vybePrimary)
                        .cornerRadius(16)
                }

                NutriErrorText(text: guardian.validationMessage)
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Unpublish \(planToUnpublish?.name ?? "this plan")?",
            isPresented: $showUnpublishConfirm,
            titleVisibility: .visible
        ) {
            Button("Unpublish", role: .destructive) {
                if let plan = planToUnpublish {
                    guardian.run { try store.unpublish(plan) }
                }
                planToUnpublish = nil
            }
            Button("Cancel", role: .cancel) { planToUnpublish = nil }
        } message: {
            Text("Members who follow it are notified. Their past logs are kept.")
        }
        .saveFailureAlert($guardian.failure)
    }

    private func requestCard(_ request: AdvisorLink) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: "person.badge.plus")
                    .font(.title3)
                    .foregroundColor(.vybePrimary)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(request.memberName).font(.headline)
                    Text("Wants guidance on \(request.focusArea.rawValue.lowercased())")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            HStack(spacing: 10) {
                NutriSecondaryButton(title: "Decline") {
                    let id = request.id
                    guardian.run { try store.respond(to: id, accept: false) }
                }
                Button {
                    let id = request.id
                    guardian.run { try store.respond(to: id, accept: true) }
                } label: {
                    Text("Accept")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.vybePrimary)
                        .cornerRadius(12)
                }
            }
        }
        .padding()
        .background(Color.vybeCard)
        .cornerRadius(16)
    }

    private func planCard(_ plan: MealPlan) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.name).font(.headline)
                    Text("\(NutritionFormat.kcal(plan.targetKcal)) · \(plan.foodCount) foods")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Text(plan.published ? "Published to \(plan.assignedTo.count)" : "Draft")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.vybePrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.vybeChip)
                    .cornerRadius(8)
            }
            HStack(spacing: 10) {
                NavigationLink {
                    NutriPlanBuilderView(editing: plan, memberId: nil)
                } label: {
                    Text("Edit")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.vybePrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.vybeChip)
                        .cornerRadius(12)
                }
                if plan.published {
                    NutriSecondaryButton(title: "Unpublish") {
                        planToUnpublish = plan
                        showUnpublishConfirm = true
                    }
                }
            }
        }
        .padding()
        .background(Color.vybeCard)
        .cornerRadius(16)
    }
}

// MARK: - Member Guidance

struct NutriMemberGuidanceView: View {
    @EnvironmentObject private var store: NutritionStore
    @StateObject private var guardian = SaveGuard()

    let link: AdvisorLink

    @State private var recommendation = ""
    @State private var showSent = false

    private var days: [DaySummary] { store.lastSevenDays(for: link.memberId) }
    private var targetKcal: Double { store.targetKcal(for: link.memberId) }
    private var mealCount: Int { days.reduce(0) { $0 + $1.mealCount } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !store.isOnline {
                    NutriOfflineBanner()
                }

                NutriHeader(title: "Member Guidance", subtitle: link.memberName)

                NutriSectionTitle("Last 7 days")

                VStack(spacing: 12) {
                    ForEach(days) { day in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(day.date.formatted(.dateTime.weekday(.abbreviated).day()))
                                    .font(.subheadline)
                                Spacer()
                                Text(day.mealCount == 0
                                     ? "—"
                                     : "\(Int(day.kcal.rounded())) / \(Int(targetKcal.rounded())) kcal")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                            }
                            ProgressBarView(progress: targetKcal > 0 ? day.kcal / targetKcal : 0)
                        }
                    }
                    Text("Calories are estimates against the member’s daily target.")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding()
                .background(Color.vybeCard)
                .cornerRadius(16)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Meal logging")
                        .font(.headline)
                    Text("\(mealCount) meal\(mealCount == 1 ? "" : "s") recorded in 7 days")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color.vybeCard)
                .cornerRadius(16)

                NutriSectionTitle("Add Recommendation")
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $recommendation)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 110)
                        .padding(8)
                    if recommendation.isEmpty {
                        Text("Write a general wellness recommendation...")
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 16)
                            .allowsHitTesting(false)
                    }
                }
                .background(Color.vybeCard)
                .cornerRadius(14)

                NutriErrorText(text: guardian.validationMessage)

                NutriPrimaryButton(title: "Send Recommendation") {
                    let text = recommendation
                    let memberId = link.memberId
                    guardian.run({
                        try store.sendRecommendation(to: memberId, text: text)
                    }, onSuccess: {
                        recommendation = ""
                        showSent = true
                    })
                }

                NavigationLink {
                    NutriPlanBuilderView(editing: nil, memberId: link.memberId)
                } label: {
                    Text("Create Meal Plan for \(link.memberName)")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.vybePrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.vybeChip)
                        .cornerRadius(14)
                }
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .alert("Recommendation sent", isPresented: $showSent) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("\(link.memberName) has been notified.")
        }
        .saveFailureAlert($guardian.failure)
    }
}

// MARK: - Create / edit Meal Plan

private struct PlanEntry: Identifiable {
    var type: MealType
    var draft: DraftFood
    var id: UUID { draft.id }
}

private enum PlanAudienceKind: String, CaseIterable, Identifiable {
    case draft = "Draft"
    case one = "One member"
    case all = "All members"

    var id: String { rawValue }
}

struct NutriPlanBuilderView: View {
    @EnvironmentObject private var store: NutritionStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var guardian = SaveGuard()

    let editing: MealPlan?

    @State private var name: String
    @State private var kcalText: String
    @State private var entries: [PlanEntry]
    @State private var audience: PlanAudienceKind
    @State private var selectedMemberId: String
    @State private var addingType: MealType = .breakfast
    @State private var showSearch = false

    init(editing: MealPlan?, memberId: String?) {
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _kcalText = State(initialValue: editing.map { NutritionFormat.exact($0.targetKcal) } ?? "2000")

        var initial: [PlanEntry] = []
        for meal in editing?.meals ?? [] {
            for item in meal.items {
                initial.append(PlanEntry(type: meal.mealType, draft: DraftFood(logged: item)))
            }
        }
        _entries = State(initialValue: initial)

        if let editing, editing.published {
            _audience = State(initialValue: editing.assignedTo.count == 1 ? .one : .all)
            _selectedMemberId = State(initialValue: editing.assignedTo.first ?? "")
        } else if let memberId {
            _audience = State(initialValue: .one)
            _selectedMemberId = State(initialValue: memberId)
        } else {
            _audience = State(initialValue: .draft)
            _selectedMemberId = State(initialValue: "")
        }
    }

    private var members: [AdvisorLink] {
        store.assignedMembers(for: editing?.advisorId ?? store.currentAdvisorId)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !store.isOnline {
                    NutriOfflineBanner()
                }

                NutriHeader(title: editing == nil ? "Create Meal Plan" : "Edit Meal Plan",
                            subtitle: "Design a daily plan for your members.")

                FormFieldBox(title: "Plan name") {
                    TextField("Enter plan name", text: $name)
                }
                FormFieldBox(title: "Daily calorie target (kcal)") {
                    TextField("e.g. 2000", text: $kcalText)
                        .keyboardType(.decimalPad)
                }

                ForEach(MealType.allCases) { type in
                    VStack(alignment: .leading, spacing: 10) {
                        NutriSectionTitle(type.cardTitle)
                        ForEach($entries) { $entry in
                            if entry.type == type {
                                NutriDraftFoodCard(draft: $entry.draft) {
                                    entries.removeAll { $0.id == entry.id }
                                }
                            }
                        }
                        NutriSecondaryButton(title: "Add food to \(type.cardTitle.lowercased())", icon: "plus") {
                            addingType = type
                            showSearch = true
                        }
                    }
                }

                NutriSectionTitle("Publish")
                Picker("Publish", selection: $audience) {
                    ForEach(PlanAudienceKind.allCases) { kind in
                        Text(kind.rawValue).tag(kind)
                    }
                }
                .pickerStyle(.segmented)

                if audience == .one {
                    if members.isEmpty {
                        Text("No members yet.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        Picker("Member", selection: $selectedMemberId) {
                            Text("Choose a member").tag("")
                            ForEach(members) { link in
                                Text(link.memberName).tag(link.memberId)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                } else if audience == .all {
                    Text(members.isEmpty
                         ? "No members yet."
                         : "Publishes to \(members.count) assigned member\(members.count == 1 ? "" : "s"). They are notified.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                } else {
                    Text("Drafts are only visible to you.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }

                NutriErrorText(text: guardian.validationMessage)

                NutriPrimaryButton(title: audience == .draft ? "Save Plan" : "Save & Publish Plan") {
                    save()
                }
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showSearch) {
            NutriFoodSearchView { food in
                entries.append(PlanEntry(type: addingType, draft: DraftFood(food: food)))
            }
        }
        .saveFailureAlert($guardian.failure)
    }

    private func save() {
        let currentEntries = entries
        let currentName = name
        let currentKcal = kcalText
        let kind = audience
        let memberId = selectedMemberId

        guardian.run({
            guard let kcal = NutritionParse.number(currentKcal) else {
                throw NutritionError.validation("Daily calorie target must be a number.")
            }
            var meals: [PlanMeal] = []
            for type in MealType.allCases {
                var items: [LoggedFood] = []
                for entry in currentEntries where entry.type == type {
                    if let problem = entry.draft.error {
                        throw NutritionError.validation("\(entry.draft.food.name): \(problem)")
                    }
                    if let logged = entry.draft.logged { items.append(logged) }
                }
                if !items.isEmpty { meals.append(PlanMeal(mealType: type, items: items)) }
            }

            var plan = editing ?? MealPlan(advisorId: store.currentAdvisorId, name: currentName, targetKcal: kcal,
                                           meals: [], assignedTo: [], published: false)
            plan.name = currentName
            plan.targetKcal = kcal
            plan.meals = meals

            let target: PlanAudience
            switch kind {
            case .draft:
                target = .draft
            case .all:
                target = .allMembers
            case .one:
                guard !memberId.isEmpty else {
                    throw NutritionError.validation(members.isEmpty ? "No members yet." : "Choose a member to publish to.")
                }
                target = .member(memberId)
            }
            try store.savePlan(plan, audience: target)
        }, onSuccess: {
            dismiss()
        })
    }
}
