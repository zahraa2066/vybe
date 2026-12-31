//
//  NutritionViews.swift
//  MyApp
//
//  Feature 5: Member screens - Nutrition, Log Meal, Food Search, custom foods,
//  edit food, target, Meal Plans and advisor requests.
//
import SwiftUI

// MARK: - Entry point (added as a tab in MainWellnessTabView)

struct NutritionRootView: View {
    @StateObject private var store = NutritionStore()

    var body: some View {
        NavigationStack {
            Group {
                if store.role == .member {
                    NutritionView()
                } else {
                    NutriAdvisorDashboardView()
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    NavigationLink {
                        NutriNotificationsView()
                    } label: {
                        Image(systemName: "bell")
                            .overlay(alignment: .topTrailing) {
                                let unread = store.unreadCount(for: store.currentRecipientId)
                                if unread > 0 {
                                    Text("\(unread)")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(4)
                                        .background(Color.vybePrimary)
                                        .clipShape(Circle())
                                        .offset(x: 8, y: -8)
                                }
                            }
                    }
                    .accessibilityLabel("Notifications")

                    Menu {
                        Button {
                            store.role = .member
                        } label: {
                            Label("Member view", systemImage: store.role == .member ? "checkmark" : "person")
                        }
                        Button {
                            store.role = .advisor
                        } label: {
                            Label("Advisor view", systemImage: store.role == .advisor ? "checkmark" : "stethoscope")
                        }
                    } label: {
                        Image(systemName: "person.2")
                    }
                    .accessibilityLabel("Switch between member and advisor")
                }
            }
        }
        .environmentObject(store)
        .tint(.vybePrimary)
    }
}

// MARK: - Nutrition (member home for food logging)

private struct NutriLogRequest: Identifiable {
    let id = UUID()
    let type: MealType
    let date: Date
}

private struct NutriEditRequest: Identifiable {
    let id = UUID()
    let meal: Meal
    let item: LoggedFood
}

private enum NutriPendingDelete {
    case item(mealId: String, itemId: String, name: String)
    case meal(mealId: String, title: String)

    var title: String {
        switch self {
        case .item(_, _, let name): return "Delete \(name)?"
        case .meal(_, let title): return "Delete the whole \(title.lowercased())?"
        }
    }
}

struct NutritionView: View {
    @EnvironmentObject private var store: NutritionStore
    @StateObject private var guardian = SaveGuard()

    @State private var date = Date()
    @State private var expanded: Set<MealType> = []
    @State private var logRequest: NutriLogRequest?
    @State private var editRequest: NutriEditRequest?
    @State private var showTargetEditor = false
    @State private var pendingDelete: NutriPendingDelete?
    @State private var showDeleteConfirm = false

    private var totals: NutritionTotals { store.totals(on: date) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !store.isOnline {
                    NutriOfflineBanner()
                }

                NutriHeader(title: "Nutrition", subtitle: "Your daily food log.")

                dateNavigator
                summaryCard
                NutriErrorText(text: guardian.validationMessage)

                ForEach(MealType.allCases) { type in
                    mealCard(type)
                }

                NutriPrimaryButton(title: "+ Add Meal") {
                    logRequest = NutriLogRequest(type: .breakfast, date: date)
                }
                .padding(.top, 2)

                VStack(spacing: 10) {
                    NavigationLink {
                        NutriMealPlansView()
                    } label: {
                        MenuRowCard(icon: "list.bullet.clipboard", title: "Meal Plans",
                                    subtitle: "Plans published by your advisor")
                    }
                    NavigationLink {
                        NutriAdvisorRequestView()
                    } label: {
                        MenuRowCard(icon: "person.badge.plus", title: "My Advisor",
                                    subtitle: "Request an advisor")
                    }
                    NavigationLink {
                        NutriCustomFoodsView()
                    } label: {
                        MenuRowCard(icon: "fork.knife", title: "My Custom Foods",
                                    subtitle: "Edit or delete foods you added")
                    }
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $logRequest) { request in
            NutriLogMealView(type: request.type, date: request.date)
        }
        .sheet(item: $editRequest) { request in
            NutriEditFoodView(meal: request.meal, item: request.item)
        }
        .sheet(isPresented: $showTargetEditor) {
            NutriTargetEditor()
        }
        .confirmationDialog(
            pendingDelete?.title ?? "Delete?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                confirmDelete()
            }
            Button("Cancel", role: .cancel) {
                pendingDelete = nil
            }
        } message: {
            Text("This can’t be undone.")
        }
        .saveFailureAlert($guardian.failure)
    }

    // MARK: Date navigation

    private var dateNavigator: some View {
        HStack(spacing: 12) {
            Button {
                shiftDay(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .frame(width: 40, height: 40)
                    .background(Color.vybeCard)
                    .clipShape(Circle())
            }
            .accessibilityLabel("Previous day")

            Spacer()

            VStack(spacing: 0) {
                Text(DayKey.label(date))
                    .font(.headline)
                    .foregroundColor(.vybePrimary)
                DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
                    .labelsHidden()
            }

            Spacer()

            Button {
                shiftDay(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .frame(width: 40, height: 40)
                    .background(Color.vybeCard)
                    .clipShape(Circle())
            }
            .disabled(DayKey.isToday(date))
            .opacity(DayKey.isToday(date) ? 0.35 : 1)
            .accessibilityLabel("Next day")
        }
        .foregroundColor(.vybePrimary)
    }

    private func shiftDay(_ delta: Int) {
        guard let next = Calendar.current.date(byAdding: .day, value: delta, to: date),
              !DayKey.isFuture(next) else { return }
        date = next
    }

    // MARK: Summary

    private var summaryCard: some View {
        let target = store.target
        let ratio = target.kcal > 0 ? totals.kcal / target.kcal : 0
        let over = totals.kcal - target.kcal

        return VStack(alignment: .leading, spacing: 10) {
            Text("Calories consumed")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.85))
            Text(NutritionFormat.kcal(totals.kcal))
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(.white)
            Text("of \(NutritionFormat.kcal(target.kcal)) · \(target.source.rawValue)")
                .font(.footnote)
                .foregroundColor(.white.opacity(0.85))

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.25)).frame(height: 6)
                    Capsule().fill(Color.white)
                        .frame(width: geo.size.width * min(max(ratio, 0), 1), height: 6)
                }
            }
            .frame(height: 6)

            Text(statusText(over: over))
                .font(.footnote)
                .foregroundColor(.white.opacity(0.9))

            HStack {
                macroColumn("Protein", totals.protein, store.target.proteinGrams)
                macroColumn("Carbs", totals.carbs, store.target.carbsGrams)
                macroColumn("Fat", totals.fat, store.target.fatGrams)
            }
            .padding(.top, 2)

            HStack {
                Text("Values are estimates.")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.7))
                Spacer()
                Button("Edit target") {
                    showTargetEditor = true
                }
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.white)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.vybePrimary)
        .cornerRadius(18)
    }

    private func statusText(over: Double) -> String {
        if totals.kcal == 0 { return "Nothing logged yet for this day." }
        if over > 0 {
            return "You’re about \(Int(over.rounded())) kcal above the target. That’s okay, it’s only an estimate."
        }
        return "About \(Int((-over).rounded())) kcal left for this day."
    }

    private func macroColumn(_ label: String, _ value: Double, _ goal: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundColor(.white.opacity(0.8))
            Text("\(NutritionFormat.num(value)) / \(Int(goal.rounded())) g")
                .font(.footnote)
                .fontWeight(.semibold)
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Meal cards

    private func mealCard(_ type: MealType) -> some View {
        let meal = store.meal(type, on: date)
        let suggestions = store.suggestions(for: type)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Image(systemName: type.icon)
                    .font(.title3)
                    .foregroundColor(.vybePrimary)
                    .frame(width: 28)

                Button {
                    guard meal != nil else { return }
                    if expanded.contains(type) { expanded.remove(type) } else { expanded.insert(type) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(type.cardTitle)
                            .font(.headline)
                            .foregroundColor(.primary)
                        Text(meal.map { NutritionFormat.kcal($0.totals.kcal) } ?? "—")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)

                if meal != nil {
                    Image(systemName: expanded.contains(type) ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Button {
                    logRequest = NutriLogRequest(type: type, date: date)
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.title2)
                        .foregroundColor(.vybePrimary)
                }
                .accessibilityLabel("Add food to \(type.cardTitle)")
            }

            if let meal, expanded.contains(type) {
                Divider()
                ForEach(meal.items) { item in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name)
                                .font(.subheadline)
                                .fontWeight(.medium)
                            Text("\(NutritionFormat.num(item.portion)) g · \(Int(item.kcal.rounded())) kcal · P \(NutritionFormat.num(item.protein)) · C \(NutritionFormat.num(item.carbs)) · F \(NutritionFormat.num(item.fat))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button {
                            editRequest = NutriEditRequest(meal: meal, item: item)
                        } label: {
                            Image(systemName: "pencil").foregroundColor(.vybePrimary)
                        }
                        .accessibilityLabel("Edit \(item.name)")
                        Button {
                            pendingDelete = .item(mealId: meal.id, itemId: item.id, name: item.name)
                            showDeleteConfirm = true
                        } label: {
                            Image(systemName: "trash").foregroundColor(.secondary)
                        }
                        .accessibilityLabel("Delete \(item.name)")
                    }
                }
                Text(NutritionFormat.macros(meal.totals) + " (estimates)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Button {
                    pendingDelete = .meal(mealId: meal.id, title: type.cardTitle)
                    showDeleteConfirm = true
                } label: {
                    Text("Delete \(type.cardTitle.lowercased())")
                        .font(.footnote)
                        .fontWeight(.semibold)
                        .foregroundColor(.red)
                }
            }

            if !suggestions.isEmpty {
                Divider()
                Text("Suggested from your plan")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.vybePrimary)
                ForEach(suggestions) { suggestion in
                    Button {
                        guardian.run {
                            try store.addSuggestion(suggestion, type: type, date: date)
                        }
                    } label: {
                        HStack {
                            Image(systemName: "plus")
                                .font(.caption)
                            Text("\(suggestion.name) · \(NutritionFormat.num(suggestion.portion)) g")
                                .font(.footnote)
                            Spacer()
                            Text("\(Int(suggestion.kcal.rounded())) kcal")
                                .font(.caption)
                        }
                        .foregroundColor(.vybePrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color.vybeInputBg)
                        .cornerRadius(10)
                    }
                }
            }
        }
        .padding()
        .background(Color.vybeCard)
        .cornerRadius(16)
    }

    private func confirmDelete() {
        guard let pending = pendingDelete else { return }
        pendingDelete = nil
        guardian.run {
            switch pending {
            case .item(let mealId, let itemId, _):
                try store.deleteItem(mealId: mealId, itemId: itemId)
            case .meal(let mealId, _):
                try store.deleteMeal(mealId: mealId)
            }
        }
    }
}

// MARK: - Log Meal

struct NutriLogMealView: View {
    @EnvironmentObject private var store: NutritionStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var guardian = SaveGuard()

    @State private var mealType: MealType
    @State private var date: Date
    @State private var drafts: [DraftFood] = []
    @State private var showSearch = false

    init(type: MealType, date: Date) {
        _mealType = State(initialValue: type)
        _date = State(initialValue: date)
    }

    private var total: NutritionTotals {
        NutritionTotals(items: drafts.compactMap { $0.logged })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !store.isOnline {
                        NutriOfflineBanner()
                    }

                    NutriHeader(title: "Log Meal", subtitle: "Build a meal that fuels your day.")

                    NutriMealTypePicker(selection: $mealType)

                    HStack {
                        Text("Date")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.vybePrimary)
                        Spacer()
                        DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
                            .labelsHidden()
                    }

                    ForEach($drafts) { $draft in
                        NutriDraftFoodCard(draft: $draft) {
                            drafts.removeAll { $0.id == draft.id }
                        }
                    }

                    Button {
                        showSearch = true
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "plus.circle")
                                .font(.title3)
                                .foregroundColor(.vybePrimary)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(drafts.isEmpty ? "Add food" : "Add another food")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                Text("Search foods and adjust your portion")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.vybeCard)
                        .cornerRadius(16)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Meal total")
                            .font(.headline)
                            .foregroundColor(.vybePrimary)
                        if drafts.isEmpty {
                            Text("—")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        } else {
                            Text("\(drafts.count) food\(drafts.count == 1 ? "" : "s") · \(NutritionFormat.kcal(total.kcal))")
                                .font(.subheadline)
                            Text(NutritionFormat.macros(total))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        Text("Nutrition values are estimates. Check your food’s label for the most accurate portion.")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    NutriErrorText(text: guardian.validationMessage)

                    NutriPrimaryButton(title: "Save Meal", enabled: !drafts.isEmpty) {
                        save()
                    }
                }
                .padding()
            }
            .background(Color.vybeBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $showSearch) {
                NutriFoodSearchView { food in
                    drafts.append(DraftFood(food: food))
                }
            }
            .saveFailureAlert($guardian.failure)
        }
    }

    private func save() {
        let currentDrafts = drafts
        let currentType = mealType
        let currentDate = date
        guardian.run({
            var items: [LoggedFood] = []
            for draft in currentDrafts {
                if let problem = draft.error {
                    throw NutritionError.validation("\(draft.food.name): \(problem)")
                }
                if let logged = draft.logged { items.append(logged) }
            }
            try store.saveMeal(date: currentDate, type: currentType, items: items)
        }, onSuccess: {
            dismiss()
        })
    }
}

// MARK: - Food Search

struct NutriFoodSearchView: View {
    @EnvironmentObject private var store: NutritionStore
    @Environment(\.dismiss) private var dismiss

    var onSelect: (FoodItem) -> Void

    @State private var query = ""
    @State private var showCustomForm = false

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                NutriHeader(title: "Food Search", subtitle: "Find food for your meal.")

                FormFieldBox(title: "Search foods") {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField("Search foods", text: $query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }

                if trimmedQuery.isEmpty {
                    recentSection
                } else {
                    resultsSection
                }

                Text("Nutrition values are estimates. Check your food’s label for the most accurate portion.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.top, 6)
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showCustomForm = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add custom food")
            }
        }
        .sheet(isPresented: $showCustomForm) {
            NavigationStack {
                NutriCustomFoodForm(editing: nil) { food in
                    query = food.name
                }
            }
        }
    }

    @ViewBuilder
    private var resultsSection: some View {
        let results = store.search(query)
        NutriSectionTitle("Results for “\(trimmedQuery)”")

        if results.isEmpty {
            VStack(spacing: 12) {
                Text("No foods found. Add a custom food.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                NutriSecondaryButton(title: "Add custom food", icon: "plus") {
                    showCustomForm = true
                }
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.vybeCard)
            .cornerRadius(16)
        } else {
            ForEach(results) { food in
                foodButton(food)
            }
        }
    }

    @ViewBuilder
    private var recentSection: some View {
        NutriSectionTitle("Recent foods")
        if store.recentFoods.isEmpty {
            Text("Foods you log will show up here. Type a name above to search.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            ForEach(store.recentFoods) { food in
                foodButton(food)
            }
        }
    }

    private func foodButton(_ food: FoodItem) -> some View {
        Button {
            onSelect(food)
            dismiss()
        } label: {
            NutriFoodRow(food: food)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Custom foods

struct NutriCustomFoodForm: View {
    @EnvironmentObject private var store: NutritionStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var guardian = SaveGuard()

    let editing: FoodItem?
    var onSaved: ((FoodItem) -> Void)? = nil

    @State private var name: String
    @State private var servingGrams: String
    @State private var kcal: String
    @State private var protein: String
    @State private var carbs: String
    @State private var fat: String

    init(editing: FoodItem?, onSaved: ((FoodItem) -> Void)? = nil) {
        self.editing = editing
        self.onSaved = onSaved
        _name = State(initialValue: editing?.name ?? "")
        _servingGrams = State(initialValue: editing.map { NutritionFormat.exact($0.servingGrams) } ?? "100")
        _kcal = State(initialValue: editing.map { NutritionFormat.exact($0.kcal) } ?? "")
        _protein = State(initialValue: editing.map { NutritionFormat.exact($0.protein) } ?? "")
        _carbs = State(initialValue: editing.map { NutritionFormat.exact($0.carbs) } ?? "")
        _fat = State(initialValue: editing.map { NutritionFormat.exact($0.fat) } ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !store.isOnline {
                    NutriOfflineBanner()
                }
                NutriHeader(title: editing == nil ? "Add Custom Food" : "Edit Custom Food",
                            subtitle: "Values are for one serving.")

                FormFieldBox(title: "Food name") {
                    TextField("Enter food name", text: $name)
                }
                FormFieldBox(title: "Serving size (g)") {
                    TextField("100", text: $servingGrams)
                        .keyboardType(.decimalPad)
                }
                FormFieldBox(title: "Calories (kcal)") {
                    TextField("0 - 5000", text: $kcal)
                        .keyboardType(.decimalPad)
                }
                FormFieldBox(title: "Protein (g)") {
                    TextField("0", text: $protein)
                        .keyboardType(.decimalPad)
                }
                FormFieldBox(title: "Carbs (g)") {
                    TextField("0", text: $carbs)
                        .keyboardType(.decimalPad)
                }
                FormFieldBox(title: "Fat (g)") {
                    TextField("0", text: $fat)
                        .keyboardType(.decimalPad)
                }

                NutriErrorText(text: guardian.validationMessage)

                NutriPrimaryButton(title: "Save Food") {
                    save()
                }
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .saveFailureAlert($guardian.failure)
    }

    private func save() {
        var saved: FoodItem?
        guardian.run({
            if let editing {
                saved = try store.updateCustomFood(id: editing.id, name: name, servingGramsText: servingGrams,
                                                   kcalText: kcal, proteinText: protein, carbsText: carbs, fatText: fat)
            } else {
                saved = try store.addCustomFood(name: name, servingGramsText: servingGrams,
                                                kcalText: kcal, proteinText: protein, carbsText: carbs, fatText: fat)
            }
        }, onSuccess: {
            if let saved { onSaved?(saved) }
            dismiss()
        })
    }
}

struct NutriCustomFoodsView: View {
    @EnvironmentObject private var store: NutritionStore
    @StateObject private var guardian = SaveGuard()

    @State private var showAdd = false
    @State private var editingFood: FoodItem?
    @State private var foodToDelete: FoodItem?
    @State private var showDeleteConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                NutriHeader(title: "My Custom Foods", subtitle: "Foods you added yourself.")

                if store.customFoods.isEmpty {
                    Text("No custom foods yet.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                }

                ForEach(store.customFoods) { food in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(food.name).font(.headline)
                            Text("\(food.summary) · C \(NutritionFormat.num(food.carbs)) · F \(NutritionFormat.num(food.fat))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button {
                            editingFood = food
                        } label: {
                            Image(systemName: "pencil").foregroundColor(.vybePrimary)
                        }
                        .accessibilityLabel("Edit \(food.name)")
                        Button {
                            foodToDelete = food
                            showDeleteConfirm = true
                        } label: {
                            Image(systemName: "trash").foregroundColor(.secondary)
                        }
                        .accessibilityLabel("Delete \(food.name)")
                    }
                    .padding()
                    .background(Color.vybeCard)
                    .cornerRadius(16)
                }

                NutriErrorText(text: guardian.validationMessage)

                NutriPrimaryButton(title: "Add custom food") {
                    showAdd = true
                }
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAdd) {
            NavigationStack { NutriCustomFoodForm(editing: nil) }
        }
        .sheet(item: $editingFood) { food in
            NavigationStack { NutriCustomFoodForm(editing: food) }
        }
        .confirmationDialog(
            "Delete \(foodToDelete?.name ?? "this food")?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let food = foodToDelete {
                    guardian.run { try store.deleteCustomFood(id: food.id) }
                }
                foodToDelete = nil
            }
            Button("Cancel", role: .cancel) { foodToDelete = nil }
        } message: {
            Text("Meals you already logged keep their values.")
        }
        .saveFailureAlert($guardian.failure)
    }
}

// MARK: - Edit a logged food

struct NutriEditFoodView: View {
    @EnvironmentObject private var store: NutritionStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var guardian = SaveGuard()

    let meal: Meal
    let item: LoggedFood

    @State private var portionText: String
    @State private var mealType: MealType

    init(meal: Meal, item: LoggedFood) {
        self.meal = meal
        self.item = item
        _portionText = State(initialValue: NutritionFormat.exact(item.portion))
        _mealType = State(initialValue: meal.mealType)
    }

    private var portion: Double? { NutritionParse.number(portionText) }

    private var preview: LoggedFood? {
        guard let portion, NutritionRules.portionGrams(portion) == nil else { return nil }
        return item.scaled(toPortion: portion)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !store.isOnline {
                        NutriOfflineBanner()
                    }
                    NutriHeader(title: item.name, subtitle: "Change the portion or the meal.")

                    NutriMealTypePicker(selection: $mealType)

                    FormFieldBox(title: "Portion (g)") {
                        TextField("Portion in grams", text: $portionText)
                            .keyboardType(.decimalPad)
                    }

                    if let preview {
                        NutriMacroCard(totals: NutritionTotals(items: [preview]))
                    } else {
                        NutriErrorText(text: "Portion must be greater than 0 and up to 5000 g.")
                    }

                    NutriErrorText(text: guardian.validationMessage)

                    NutriPrimaryButton(title: "Save Changes", enabled: preview != nil) {
                        let mealId = meal.id
                        let itemId = item.id
                        let newType = mealType
                        let value = portion ?? 0
                        guardian.run({
                            try store.updateItem(mealId: mealId, itemId: itemId, portion: value, newType: newType)
                        }, onSuccess: { dismiss() })
                    }
                }
                .padding()
            }
            .background(Color.vybeBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .saveFailureAlert($guardian.failure)
        }
    }
}

// MARK: - Daily target

struct NutriTargetEditor: View {
    @EnvironmentObject private var store: NutritionStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var guardian = SaveGuard()

    @State private var text = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    NutriHeader(title: "Daily Target",
                                subtitle: "Currently \(NutritionFormat.kcal(store.target.kcal)) · \(store.target.source.rawValue)")

                    FormFieldBox(title: "Calories per day (kcal)") {
                        TextField("e.g. 2000", text: $text)
                            .keyboardType(.decimalPad)
                    }

                    Text("Your advisor’s plan can also set this target when you follow it. Targets are estimates, not medical advice.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    NutriErrorText(text: guardian.validationMessage)

                    NutriPrimaryButton(title: "Save Target") {
                        let value = text
                        guardian.run({ try store.setTarget(kcalText: value) }, onSuccess: { dismiss() })
                    }

                    NutriSecondaryButton(title: "Use profile default (2,000 kcal)") {
                        guardian.run({ try store.resetTargetToProfile() }, onSuccess: { dismiss() })
                    }
                }
                .padding()
            }
            .background(Color.vybeBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                text = NutritionFormat.exact(store.target.kcal)
            }
            .saveFailureAlert($guardian.failure)
        }
    }
}

// MARK: - Meal plans (member)

struct NutriMealPlansView: View {
    @EnvironmentObject private var store: NutritionStore
    @StateObject private var guardian = SaveGuard()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !store.isOnline {
                    NutriOfflineBanner()
                }
                NutriHeader(title: "Meal Plans", subtitle: "Plans published by your advisor.")

                if store.availablePlans.isEmpty {
                    Text("No meal plans yet. Plans your advisor publishes for you will appear here.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                }

                ForEach(store.availablePlans) { plan in
                    planCard(plan)
                }

                NutriErrorText(text: guardian.validationMessage)
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .saveFailureAlert($guardian.failure)
    }

    private func planCard(_ plan: MealPlan) -> some View {
        let following = store.isFollowing(plan)
        return VStack(alignment: .leading, spacing: 10) {
            Text(plan.name)
                .font(.headline)
            Text("\(store.advisor(plan.advisorId)?.name ?? "Advisor") · \(NutritionFormat.kcal(plan.targetKcal)) per day")
                .font(.caption)
                .foregroundColor(.secondary)

            ForEach(MealType.allCases) { type in
                let items = plan.items(for: type)
                if !items.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(type.cardTitle)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.vybePrimary)
                        Text(items.map { $0.name }.joined(separator: ", "))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
            }

            if following {
                NutriSecondaryButton(title: "Following · tap to unfollow", icon: "checkmark") {
                    guardian.run { try store.unfollow(plan) }
                }
                Text("Its meals show as one-tap suggestions on your Nutrition screen.")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            } else {
                NutriPrimaryButton(title: "Follow") {
                    guardian.run { try store.follow(plan) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.vybeCard)
        .cornerRadius(16)
    }
}

// MARK: - Request an advisor (member)

struct NutriAdvisorRequestView: View {
    @EnvironmentObject private var store: NutritionStore
    @StateObject private var guardian = SaveGuard()

    @State private var focus: FocusArea = .nutritionGoals

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !store.isOnline {
                    NutriOfflineBanner()
                }
                NutriHeader(title: "My Advisor", subtitle: "Choose an approved advisor to guide you.")

                HStack {
                    Text("Focus area")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.vybePrimary)
                    Spacer()
                    Picker("Focus area", selection: $focus) {
                        ForEach(FocusArea.allCases) { area in
                            Text(area.rawValue).tag(area)
                        }
                    }
                    .pickerStyle(.menu)
                }

                ForEach(store.advisors) { advisor in
                    advisorCard(advisor)
                }

                NutriErrorText(text: guardian.validationMessage)
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .saveFailureAlert($guardian.failure)
    }

    private func advisorCard(_ advisor: AdvisorProfile) -> some View {
        let link = store.link(withAdvisor: advisor.id)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: "person")
                    .font(.title3)
                    .foregroundColor(.vybePrimary)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(advisor.name).font(.headline)
                    Text(advisor.specialty)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if let link {
                    Text(link.status.label)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.vybePrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.vybeChip)
                        .cornerRadius(8)
                }
            }

            if link == nil || link?.status == .declined {
                NutriPrimaryButton(title: link?.status == .declined ? "Request again" : "Request advisor") {
                    let id = advisor.id
                    let area = focus
                    guardian.run { try store.requestAdvisor(id, focus: area) }
                }
            }
        }
        .padding()
        .background(Color.vybeCard)
        .cornerRadius(16)
    }
}
