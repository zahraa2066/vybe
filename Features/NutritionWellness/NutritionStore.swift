//
//  NutritionStore.swift
//  MyApp
//
//  Feature 5: Nutrition & Meal Logging with Advisor Meal Plans
//
//  Holds all nutrition data and business rules. Data is kept on the device
//  (UserDefaults) under keys named after the Firebase collections in the spec,
//  so the persistence functions can later be swapped for Firestore reads/writes
//  without changing any view.
//
import Foundation
import Combine
import Network

enum PlanAudience: Hashable {
    case draft
    case allMembers
    case member(String)
}

@MainActor
final class NutritionStore: ObservableObject {
    // Identity (the app has no sign-in yet, so the member is the local user).
    nonisolated static let memberId = "local_user"
    static let memberName = "Alex Morgan"

    // Collections
    @Published private(set) var meals: [Meal] = []
    @Published private(set) var customFoods: [FoodItem] = []
    @Published private(set) var recentFoods: [FoodItem] = []
    @Published private(set) var target: NutritionTarget = .defaultTarget
    @Published private(set) var plans: [MealPlan] = []
    @Published private(set) var links: [AdvisorLink] = []
    @Published private(set) var notifications: [NutritionNotification] = []
    @Published private(set) var followedPlanIds: [String] = []

    // Session state
    @Published var role: NutritionRole = .member {
        didSet { UserDefaults.standard.set(role.rawValue, forKey: Key.role) }
    }
    @Published var currentAdvisorId: String = "adv_1" {
        didSet { UserDefaults.standard.set(currentAdvisorId, forKey: Key.advisorId) }
    }
    @Published private(set) var isOnline = true

    let advisors: [AdvisorProfile] = [
        AdvisorProfile(id: "adv_1", name: "Dr. Lina Hassan", specialty: "Balanced eating"),
        AdvisorProfile(id: "adv_2", name: "Omar Rahman", specialty: "Sports nutrition"),
        AdvisorProfile(id: "adv_3", name: "Priya Nair", specialty: "Plant-based diets")
    ]

    private let demoMembers: [(id: String, name: String, focus: FocusArea)] = [
        ("demo_sarah", "Sarah Lee", .dailyHabits),
        ("demo_mia", "Mia James", .wellnessProgress)
    ]

    private let monitor = NWPathMonitor()

    private enum Key {
        static let meals = "nutrition_meals"
        static let customFoods = "nutrition_customFoods"
        static let recent = "nutrition_recentFoods"
        static let target = "nutrition_target"
        static let plans = "nutrition_mealPlans"
        static let links = "nutrition_advisorLinks"
        static let notifications = "nutrition_notifications"
        static let followed = "nutrition_followedPlans"
        static let role = "nutrition_role"
        static let advisorId = "nutrition_currentAdvisor"
        static let seeded = "nutrition_seeded_v1"
    }

    init() {
        load()
        seedDemoDataIfNeeded()
        startMonitoringConnection()
    }

    // MARK: - Connectivity

    private func startMonitoringConnection() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor [weak self] in
                self?.isOnline = online
            }
        }
        monitor.start(queue: DispatchQueue(label: "nutrition.connectivity"))
    }

    private func requireOnline() throws {
        guard isOnline else { throw NutritionError.offline }
    }

    // MARK: - Persistence

    private func load() {
        let defaults = UserDefaults.standard
        func decode<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
            guard let data = defaults.data(forKey: key) else { return nil }
            return try? JSONDecoder().decode(T.self, from: data)
        }
        meals = decode([Meal].self, Key.meals) ?? []
        customFoods = decode([FoodItem].self, Key.customFoods) ?? []
        recentFoods = decode([FoodItem].self, Key.recent) ?? []
        target = decode(NutritionTarget.self, Key.target) ?? .defaultTarget
        plans = decode([MealPlan].self, Key.plans) ?? []
        links = decode([AdvisorLink].self, Key.links) ?? []
        notifications = decode([NutritionNotification].self, Key.notifications) ?? []
        followedPlanIds = decode([String].self, Key.followed) ?? []
        if let raw = defaults.string(forKey: Key.role), let saved = NutritionRole(rawValue: raw) {
            role = saved
        }
        if let adv = defaults.string(forKey: Key.advisorId), advisors.contains(where: { $0.id == adv }) {
            currentAdvisorId = adv
        }
    }

    private func write<T: Encodable>(_ value: T, key: String) throws {
        guard let data = try? JSONEncoder().encode(value) else { throw NutritionError.saveFailed }
        UserDefaults.standard.set(data, forKey: key)
    }

    private func persistMeals() throws { try write(meals, key: Key.meals) }
    private func persistCustomFoods() throws { try write(customFoods, key: Key.customFoods) }
    private func persistRecent() throws { try write(recentFoods, key: Key.recent) }
    private func persistTarget() throws { try write(target, key: Key.target) }
    private func persistPlans() throws { try write(plans, key: Key.plans) }
    private func persistLinks() throws { try write(links, key: Key.links) }
    private func persistNotifications() throws { try write(notifications, key: Key.notifications) }
    private func persistFollowed() throws { try write(followedPlanIds, key: Key.followed) }

    // MARK: - Demo data (so the advisor screens have something to review)

    private func seedDemoDataIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: Key.seeded) else { return }

        let food = NutritionFoodList.all
        func pick(_ name: String, grams: Double? = nil) -> LoggedFood {
            let item = food.first(where: { $0.name == name }) ?? food[0]
            return item.logged(grams: grams ?? item.servingGrams)
        }

        let cal = Calendar.current
        for (index, member) in demoMembers.enumerated() {
            links.append(AdvisorLink(advisorId: "adv_1", memberId: member.id, memberName: member.name,
                                     focusArea: member.focus, status: .accepted))
            // Six recent days of simple logs (leaves "today" empty).
            for back in 1...6 {
                guard let day = cal.date(byAdding: .day, value: -back, to: Date()) else { continue }
                let key = DayKey.string(from: day)
                let breakfast = (back + index) % 2 == 0 ? pick("Rolled oats") : pick("Scrambled eggs")
                let lunch = pick("Grilled chicken breast", grams: 150)
                let rice = pick("Brown rice, cooked")
                let extras = (back + index) % 3 == 0 ? [pick("Banana")] : []
                var list: [(MealType, [LoggedFood])] = [(.breakfast, [breakfast]), (.lunch, [lunch, rice])]
                if (back + index) % 3 != 1 { list.append((.dinner, [pick("Salmon fillet", grams: 140), pick("Broccoli")])) }
                if !extras.isEmpty { list.append((.snack, extras)) }
                for (type, items) in list {
                    var meal = Meal(id: UUID().uuidString, userId: member.id, date: key, mealType: type,
                                    items: items, totals: .zero)
                    meal.recalculate()
                    meals.append(meal)
                }
            }
        }

        plans.append(MealPlan(
            advisorId: "adv_1",
            name: "Balanced 2,000 kcal",
            targetKcal: 2000,
            meals: [
                PlanMeal(mealType: .breakfast, items: [pick("Rolled oats"), pick("Banana")]),
                PlanMeal(mealType: .lunch, items: [pick("Grilled chicken breast", grams: 150), pick("Brown rice, cooked"), pick("Mixed salad greens")]),
                PlanMeal(mealType: .dinner, items: [pick("Salmon fillet", grams: 140), pick("Sweet potato"), pick("Broccoli")]),
                PlanMeal(mealType: .snack, items: [pick("Greek yogurt"), pick("Almonds")])
            ],
            assignedTo: demoMembers.map { $0.id },
            published: true
        ))

        UserDefaults.standard.set(true, forKey: Key.seeded)
        try? persistMeals()
        try? persistLinks()
        try? persistPlans()
    }

    // MARK: - Member: reading meals

    func meals(on date: Date, userId: String = NutritionStore.memberId) -> [Meal] {
        let key = DayKey.string(from: date)
        return meals.filter { $0.userId == userId && $0.date == key }
    }

    func meal(_ type: MealType, on date: Date, userId: String = NutritionStore.memberId) -> Meal? {
        meals(on: date, userId: userId).first(where: { $0.mealType == type })
    }

    func totals(on date: Date, userId: String = NutritionStore.memberId) -> NutritionTotals {
        meals(on: date, userId: userId).reduce(.zero) { $0 + $1.totals }
    }

    // MARK: - Member: logging

    /// Adds foods to the meal of that type on that day (creating the meal if needed).
    func saveMeal(date: Date, type: MealType, items: [LoggedFood]) throws {
        guard !DayKey.isFuture(date) else {
            throw NutritionError.validation("Future dates can't be logged.")
        }
        guard !items.isEmpty else {
            throw NutritionError.validation("Add at least one food before saving.")
        }
        for item in items {
            if let message = NutritionRules.portionGrams(item.portion) {
                throw NutritionError.validation("\(item.name): \(message)")
            }
        }
        try requireOnline()

        let backupMeals = meals
        let backupRecent = recentFoods
        do {
            insert(items: items, type: type, date: date)
            rememberRecent(items: items)
            try persistMeals()
            try persistRecent()
        } catch {
            meals = backupMeals
            recentFoods = backupRecent
            throw error
        }
    }

    /// One-tap add of a plan suggestion.
    func addSuggestion(_ item: LoggedFood, type: MealType, date: Date) throws {
        try saveMeal(date: date, type: type, items: [item])
    }

    private func insert(items: [LoggedFood], type: MealType, date: Date, userId: String = NutritionStore.memberId) {
        let key = DayKey.string(from: date)
        let fresh = items.map { item -> LoggedFood in
            var copy = item
            copy.id = UUID().uuidString
            return copy
        }
        if let index = meals.firstIndex(where: { $0.userId == userId && $0.date == key && $0.mealType == type }) {
            meals[index].items.append(contentsOf: fresh)
            meals[index].recalculate()
        } else {
            var meal = Meal(id: UUID().uuidString, userId: userId, date: key, mealType: type, items: fresh, totals: .zero)
            meal.recalculate()
            meals.append(meal)
        }
    }

    private func rememberRecent(items: [LoggedFood]) {
        let catalog = NutritionFoodList.all + customFoods
        for item in items {
            guard let food = catalog.first(where: { $0.name == item.name }) else { continue }
            recentFoods.removeAll { $0.id == food.id }
            recentFoods.insert(food, at: 0)
        }
        if recentFoods.count > 8 { recentFoods = Array(recentFoods.prefix(8)) }
    }

    /// Change the portion and/or the meal of a logged food.
    func updateItem(mealId: String, itemId: String, portion: Double, newType: MealType) throws {
        if let message = NutritionRules.portionGrams(portion) { throw NutritionError.validation(message) }
        try requireOnline()
        guard let mealIndex = meals.firstIndex(where: { $0.id == mealId }),
              let itemIndex = meals[mealIndex].items.firstIndex(where: { $0.id == itemId }) else { return }

        let backup = meals
        do {
            let original = meals[mealIndex]
            let updated = original.items[itemIndex].scaled(toPortion: portion)
            if newType == original.mealType {
                meals[mealIndex].items[itemIndex] = updated
                meals[mealIndex].recalculate()
            } else {
                meals[mealIndex].items.remove(at: itemIndex)
                meals[mealIndex].recalculate()
                if let date = dateFromKey(original.date) {
                    insert(items: [updated], type: newType, date: date, userId: original.userId)
                }
                meals.removeAll { $0.items.isEmpty }
            }
            try persistMeals()
        } catch {
            meals = backup
            throw error
        }
    }

    func deleteItem(mealId: String, itemId: String) throws {
        try requireOnline()
        guard let mealIndex = meals.firstIndex(where: { $0.id == mealId }) else { return }
        let backup = meals
        do {
            meals[mealIndex].items.removeAll { $0.id == itemId }
            meals[mealIndex].recalculate()
            meals.removeAll { $0.items.isEmpty }
            try persistMeals()
        } catch {
            meals = backup
            throw error
        }
    }

    func deleteMeal(mealId: String) throws {
        try requireOnline()
        let backup = meals
        do {
            meals.removeAll { $0.id == mealId }
            try persistMeals()
        } catch {
            meals = backup
            throw error
        }
    }

    private func dateFromKey(_ key: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: key)
    }

    // MARK: - Member: daily target

    func setTarget(kcalText: String) throws {
        guard let value = NutritionParse.number(kcalText), value > 0, value <= 5000 else {
            throw NutritionError.validation("Daily target must be greater than 0 and up to 5000 kcal.")
        }
        try requireOnline()
        let backup = target
        target = NutritionTarget(kcal: value.rounded(), source: .member)
        do { try persistTarget() } catch { target = backup; throw error }
    }

    func resetTargetToProfile() throws {
        try requireOnline()
        let backup = target
        target = .defaultTarget
        do { try persistTarget() } catch { target = backup; throw error }
    }

    func targetKcal(for memberId: String) -> Double {
        memberId == NutritionStore.memberId ? target.kcal : NutritionTarget.defaultTarget.kcal
    }

    // MARK: - Foods

    /// Fixed list plus the member's custom foods, best matches first.
    func search(_ query: String) -> [FoodItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        let matches = (customFoods + NutritionFoodList.all).filter { $0.name.localizedCaseInsensitiveContains(q) }
        return matches.sorted { a, b in
            let aPrefix = a.name.lowercased().hasPrefix(q.lowercased())
            let bPrefix = b.name.lowercased().hasPrefix(q.lowercased())
            if aPrefix != bPrefix { return aPrefix }
            return a.name < b.name
        }
    }

    private func buildCustomFood(id: String, name: String, servingGramsText: String, kcalText: String,
                                 proteinText: String, carbsText: String, fatText: String) throws -> FoodItem {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let m = NutritionRules.foodName(trimmed) { throw NutritionError.validation(m) }
        guard let grams = NutritionParse.number(servingGramsText), grams > 0, grams <= 5000 else {
            throw NutritionError.validation("Serving size must be greater than 0 and up to 5000 g.")
        }
        if let m = NutritionRules.calories(kcalText) { throw NutritionError.validation(m) }
        if let m = NutritionRules.macro(proteinText, label: "Protein") { throw NutritionError.validation(m) }
        if let m = NutritionRules.macro(carbsText, label: "Carbs") { throw NutritionError.validation(m) }
        if let m = NutritionRules.macro(fatText, label: "Fat") { throw NutritionError.validation(m) }
        return FoodItem(
            id: id,
            name: trimmed,
            servingLabel: NutritionFormat.num(grams) + " g",
            servingGrams: grams,
            kcal: NutritionParse.number(kcalText) ?? 0,
            protein: NutritionParse.number(proteinText) ?? 0,
            carbs: NutritionParse.number(carbsText) ?? 0,
            fat: NutritionParse.number(fatText) ?? 0,
            isCustom: true
        )
    }

    @discardableResult
    func addCustomFood(name: String, servingGramsText: String, kcalText: String,
                       proteinText: String, carbsText: String, fatText: String) throws -> FoodItem {
        let food = try buildCustomFood(id: "custom_" + UUID().uuidString, name: name, servingGramsText: servingGramsText,
                                       kcalText: kcalText, proteinText: proteinText, carbsText: carbsText, fatText: fatText)
        try requireOnline()
        let backup = customFoods
        customFoods.append(food)
        do { try persistCustomFoods() } catch { customFoods = backup; throw error }
        return food
    }

    @discardableResult
    func updateCustomFood(id: String, name: String, servingGramsText: String, kcalText: String,
                          proteinText: String, carbsText: String, fatText: String) throws -> FoodItem {
        let food = try buildCustomFood(id: id, name: name, servingGramsText: servingGramsText,
                                       kcalText: kcalText, proteinText: proteinText, carbsText: carbsText, fatText: fatText)
        try requireOnline()
        guard let index = customFoods.firstIndex(where: { $0.id == id }) else { return food }
        let backup = customFoods
        let backupRecent = recentFoods
        customFoods[index] = food
        if let r = recentFoods.firstIndex(where: { $0.id == id }) { recentFoods[r] = food }
        do {
            try persistCustomFoods()
            try persistRecent()
        } catch {
            customFoods = backup
            recentFoods = backupRecent
            throw error
        }
        return food
    }

    func deleteCustomFood(id: String) throws {
        try requireOnline()
        let backup = customFoods
        let backupRecent = recentFoods
        customFoods.removeAll { $0.id == id }
        recentFoods.removeAll { $0.id == id }
        do {
            try persistCustomFoods()
            try persistRecent()
        } catch {
            customFoods = backup
            recentFoods = backupRecent
            throw error
        }
    }

    // MARK: - Advisor links

    func advisor(_ id: String) -> AdvisorProfile? { advisors.first(where: { $0.id == id }) }

    var currentAdvisor: AdvisorProfile { advisor(currentAdvisorId) ?? advisors[0] }

    func link(withAdvisor advisorId: String) -> AdvisorLink? {
        links
            .filter { $0.memberId == NutritionStore.memberId && $0.advisorId == advisorId }
            .max(by: { $0.createdAt < $1.createdAt })
    }

    func requestAdvisor(_ advisorId: String, focus: FocusArea) throws {
        if let existing = link(withAdvisor: advisorId), existing.status != .declined {
            throw NutritionError.validation(existing.status == .pending
                                            ? "Your request is already waiting for a reply."
                                            : "This advisor is already assigned to you.")
        }
        try requireOnline()
        let backupLinks = links
        let backupNotes = notifications
        links.append(AdvisorLink(advisorId: advisorId, memberId: NutritionStore.memberId,
                                 memberName: NutritionStore.memberName, focusArea: focus, status: .pending))
        notify(advisorId, "New member request", "\(NutritionStore.memberName) would like you as their advisor (\(focus.rawValue)).")
        do {
            try persistLinks()
            try persistNotifications()
        } catch {
            links = backupLinks
            notifications = backupNotes
            throw error
        }
    }

    func respond(to linkId: String, accept: Bool) throws {
        guard let index = links.firstIndex(where: { $0.id == linkId }) else { return }
        try requireOnline()
        let backupLinks = links
        let backupNotes = notifications
        links[index].status = accept ? .accepted : .declined
        let advisorName = advisor(links[index].advisorId)?.name ?? "Your advisor"
        notify(links[index].memberId,
               accept ? "Request accepted" : "Request declined",
               accept ? "\(advisorName) accepted your request and can now see your nutrition."
                      : "\(advisorName) declined your request. You can choose another advisor.")
        do {
            try persistLinks()
            try persistNotifications()
        } catch {
            links = backupLinks
            notifications = backupNotes
            throw error
        }
    }

    func pendingRequests(for advisorId: String) -> [AdvisorLink] {
        links.filter { $0.advisorId == advisorId && $0.status == .pending }
    }

    func assignedMembers(for advisorId: String) -> [AdvisorLink] {
        links.filter { $0.advisorId == advisorId && $0.status == .accepted }
    }

    // MARK: - Advisor: member guidance

    /// Last 7 days (oldest first, ending today).
    func lastSevenDays(for memberId: String) -> [DaySummary] {
        let cal = Calendar.current
        return (0..<7).reversed().compactMap { back in
            guard let day = cal.date(byAdding: .day, value: -back, to: Date()) else { return nil }
            let dayMeals = meals(on: day, userId: memberId)
            return DaySummary(key: DayKey.string(from: day), date: day,
                              kcal: dayMeals.reduce(0) { $0 + $1.totals.kcal },
                              mealCount: dayMeals.count)
        }
    }

    func sendRecommendation(to memberId: String, text: String) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 && trimmed.count <= 500 else {
            throw NutritionError.validation("Recommendation must be 2-500 characters.")
        }
        try requireOnline()
        let backup = notifications
        notify(memberId, "New recommendation from \(currentAdvisor.name)", trimmed)
        do { try persistNotifications() } catch { notifications = backup; throw error }
    }

    // MARK: - Meal plans

    func plans(by advisorId: String) -> [MealPlan] {
        plans.filter { $0.advisorId == advisorId }.sorted { $0.updatedAt > $1.updatedAt }
    }

    /// Published plans assigned to the member.
    var availablePlans: [MealPlan] {
        plans.filter { $0.published && $0.assignedTo.contains(NutritionStore.memberId) }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    func isFollowing(_ plan: MealPlan) -> Bool { followedPlanIds.contains(plan.id) }

    func follow(_ plan: MealPlan) throws {
        try requireOnline()
        let backupFollowed = followedPlanIds
        let backupTarget = target
        if !followedPlanIds.contains(plan.id) { followedPlanIds.append(plan.id) }
        target = NutritionTarget(kcal: plan.targetKcal, source: .advisor)
        do {
            try persistFollowed()
            try persistTarget()
        } catch {
            followedPlanIds = backupFollowed
            target = backupTarget
            throw error
        }
    }

    func unfollow(_ plan: MealPlan) throws {
        try requireOnline()
        let backupFollowed = followedPlanIds
        let backupTarget = target
        followedPlanIds.removeAll { $0 == plan.id }
        if target.source == .advisor { target = .defaultTarget }
        do {
            try persistFollowed()
            try persistTarget()
        } catch {
            followedPlanIds = backupFollowed
            target = backupTarget
            throw error
        }
    }

    /// Foods from followed, published plans for a meal type (one-tap suggestions).
    func suggestions(for type: MealType) -> [LoggedFood] {
        availablePlans
            .filter { followedPlanIds.contains($0.id) }
            .flatMap { $0.items(for: type) }
    }

    /// Creates or updates a plan and (optionally) publishes it.
    func savePlan(_ plan: MealPlan, audience: PlanAudience) throws {
        var draft = plan
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count >= 2 && name.count <= 50 else {
            throw NutritionError.validation("Plan name must be 2-50 characters.")
        }
        guard draft.targetKcal > 0 && draft.targetKcal <= 5000 else {
            throw NutritionError.validation("Daily calorie target must be greater than 0 and up to 5000.")
        }
        draft.meals = draft.meals.filter { !$0.items.isEmpty }
        guard !draft.meals.isEmpty else {
            throw NutritionError.validation("Add at least one food to the plan.")
        }
        draft.name = name

        let previous = plans.first(where: { $0.id == draft.id })
        let previouslyAssigned = Set(previous?.assignedTo ?? [])

        switch audience {
        case .draft:
            draft.published = false
        case .allMembers:
            let ids = assignedMembers(for: draft.advisorId).map { $0.memberId }
            guard !ids.isEmpty else { throw NutritionError.validation("No members yet.") }
            draft.assignedTo = ids
            draft.published = true
        case .member(let id):
            draft.assignedTo = [id]
            draft.published = true
        }
        draft.updatedAt = Date()
        try requireOnline()

        let backupPlans = plans
        let backupNotes = notifications
        if let index = plans.firstIndex(where: { $0.id == draft.id }) {
            plans[index] = draft
        } else {
            plans.append(draft)
        }

        if draft.published {
            for memberId in draft.assignedTo {
                if previous?.published == true && previouslyAssigned.contains(memberId) {
                    if followedPlanIds.contains(draft.id) && memberId == NutritionStore.memberId {
                        notify(memberId, "Meal plan updated", "\"\(draft.name)\" was updated by your advisor.")
                    }
                } else {
                    notify(memberId, "New meal plan", "\(advisor(draft.advisorId)?.name ?? "Your advisor") published \"\(draft.name)\".")
                }
            }
        }
        do {
            try persistPlans()
            try persistNotifications()
        } catch {
            plans = backupPlans
            notifications = backupNotes
            throw error
        }
    }

    func unpublish(_ plan: MealPlan) throws {
        guard let index = plans.firstIndex(where: { $0.id == plan.id }) else { return }
        try requireOnline()
        let backupPlans = plans
        let backupNotes = notifications
        let wasFollowedByMember = followedPlanIds.contains(plan.id) && plan.assignedTo.contains(NutritionStore.memberId)
        plans[index].published = false
        plans[index].updatedAt = Date()
        if wasFollowedByMember {
            notify(NutritionStore.memberId, "Meal plan unpublished",
                   "\"\(plan.name)\" is no longer available. Your past logs are kept.")
        }
        do {
            try persistPlans()
            try persistNotifications()
        } catch {
            plans = backupPlans
            notifications = backupNotes
            throw error
        }
    }

    // MARK: - Notifications

    private func notify(_ recipientId: String, _ title: String, _ message: String) {
        notifications.insert(NutritionNotification(recipientId: recipientId, title: title, message: message), at: 0)
    }

    func notifications(for recipientId: String) -> [NutritionNotification] {
        notifications.filter { $0.recipientId == recipientId }.sorted { $0.date > $1.date }
    }

    func unreadCount(for recipientId: String) -> Int {
        notifications.filter { $0.recipientId == recipientId && !$0.read }.count
    }

    func markAllRead(for recipientId: String) {
        var changed = false
        for index in notifications.indices where notifications[index].recipientId == recipientId && !notifications[index].read {
            notifications[index].read = true
            changed = true
        }
        if changed { try? persistNotifications() }
    }

    /// The id whose notifications the current role should see.
    var currentRecipientId: String {
        role == .member ? NutritionStore.memberId : currentAdvisorId
    }
}
