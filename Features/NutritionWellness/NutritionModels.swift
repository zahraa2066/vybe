//
//  NutritionModels.swift
//  MyApp
//
//  Feature 5: Nutrition & Meal Logging with Advisor Meal Plans
//
//  Data shapes mirror the Firebase collections from the feature spec:
//    meals/{id}                 -> Meal
//    customFoods/{uid}/{id}     -> FoodItem (isCustom == true)
//    foodList (fixed in app)    -> NutritionFoodList.all
//    users/{uid}.nutritionTarget-> NutritionTarget
//    mealPlans/{id}             -> MealPlan
//    advisorLinks/{id}          -> AdvisorLink
//
import Foundation
import SwiftUI

// MARK: - Meal type

enum MealType: String, CaseIterable, Codable, Identifiable {
    case breakfast = "Breakfast"
    case lunch = "Lunch"
    case dinner = "Dinner"
    case snack = "Snack"

    var id: String { rawValue }

    /// Title used on the Nutrition meal cards ("Snacks" in the design).
    var cardTitle: String { self == .snack ? "Snacks" : rawValue }

    var icon: String {
        switch self {
        case .breakfast: return "sunrise"
        case .lunch: return "sun.max"
        case .dinner: return "moon"
        case .snack: return "leaf"
        }
    }
}

// MARK: - Foods

/// A food with its nutrition values for ONE serving.
struct FoodItem: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var servingLabel: String
    var servingGrams: Double
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var isCustom: Bool = false

    var summary: String {
        "Per \(servingLabel) · \(Int(kcal.rounded())) kcal · P \(NutritionFormat.num(protein)) g"
    }

    /// Scales this food to a portion in grams.
    func logged(grams: Double) -> LoggedFood {
        let ratio = servingGrams > 0 ? grams / servingGrams : 0
        return LoggedFood(
            id: UUID().uuidString,
            name: name,
            portion: grams,
            kcal: kcal * ratio,
            protein: protein * ratio,
            carbs: carbs * ratio,
            fat: fat * ratio
        )
    }
}

/// One food inside a saved meal: items[{name, portion, kcal, protein, carbs, fat}]
struct LoggedFood: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var portion: Double   // grams
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double

    /// Same food at a different portion (values scale proportionally).
    func scaled(toPortion newPortion: Double) -> LoggedFood {
        var copy = self
        guard portion > 0 else { return copy }
        let ratio = newPortion / portion
        copy.portion = newPortion
        copy.kcal = kcal * ratio
        copy.protein = protein * ratio
        copy.carbs = carbs * ratio
        copy.fat = fat * ratio
        return copy
    }
}

struct NutritionTotals: Codable, Hashable {
    var kcal: Double = 0
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0

    static let zero = NutritionTotals()

    static func + (lhs: NutritionTotals, rhs: NutritionTotals) -> NutritionTotals {
        NutritionTotals(
            kcal: lhs.kcal + rhs.kcal,
            protein: lhs.protein + rhs.protein,
            carbs: lhs.carbs + rhs.carbs,
            fat: lhs.fat + rhs.fat
        )
    }

    init(kcal: Double = 0, protein: Double = 0, carbs: Double = 0, fat: Double = 0) {
        self.kcal = kcal
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
    }

    init(items: [LoggedFood]) {
        var total = NutritionTotals()
        for item in items {
            total.kcal += item.kcal
            total.protein += item.protein
            total.carbs += item.carbs
            total.fat += item.fat
        }
        self = total
    }
}

// MARK: - Meals

/// meals/{id}: one document per member, day and meal type.
struct Meal: Identifiable, Codable, Hashable {
    var id: String
    var userId: String
    var date: String          // yyyy-MM-dd
    var mealType: MealType
    var items: [LoggedFood]
    var totals: NutritionTotals

    mutating func recalculate() {
        totals = NutritionTotals(items: items)
    }
}

// MARK: - Target

enum TargetSource: String, Codable {
    case profile = "Profile default"
    case advisor = "Advisor plan"
    case member = "Set by you"
}

/// users/{uid}.nutritionTarget
struct NutritionTarget: Codable, Hashable {
    var kcal: Double
    var source: TargetSource

    static let defaultTarget = NutritionTarget(kcal: 2000, source: .profile)

    // Simple 20 / 50 / 30 split (protein / carbs / fat by energy).
    var proteinGrams: Double { kcal * 0.20 / 4 }
    var carbsGrams: Double { kcal * 0.50 / 4 }
    var fatGrams: Double { kcal * 0.30 / 9 }
}

// MARK: - Meal plans

struct PlanMeal: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var mealType: MealType
    var items: [LoggedFood]
}

/// mealPlans/{id}
struct MealPlan: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var advisorId: String
    var name: String
    var targetKcal: Double
    var meals: [PlanMeal]
    var assignedTo: [String]
    var published: Bool
    var updatedAt: Date = Date()

    func items(for type: MealType) -> [LoggedFood] {
        meals.filter { $0.mealType == type }.flatMap { $0.items }
    }

    var foodCount: Int { meals.reduce(0) { $0 + $1.items.count } }
}

// MARK: - Advisors

struct AdvisorProfile: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var specialty: String
}

enum LinkStatus: String, Codable {
    case pending
    case accepted
    case declined

    var label: String {
        switch self {
        case .pending: return "Pending"
        case .accepted: return "Accepted"
        case .declined: return "Declined"
        }
    }
}

enum FocusArea: String, CaseIterable, Codable, Identifiable {
    case nutritionGoals = "Nutrition goals"
    case dailyHabits = "Daily habits"
    case wellnessProgress = "Wellness progress"

    var id: String { rawValue }
}

/// advisorLinks/{id}
struct AdvisorLink: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var advisorId: String
    var memberId: String
    var memberName: String
    var focusArea: FocusArea
    var status: LinkStatus
    var createdAt: Date = Date()
}

// MARK: - Notifications

struct NutritionNotification: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var recipientId: String
    var title: String
    var message: String
    var date: Date = Date()
    var read: Bool = false
}

enum NutritionRole: String, Codable {
    case member
    case advisor
}

// MARK: - Week summary (Member Guidance)

struct DaySummary: Identifiable {
    var id: String { key }
    let key: String
    let date: Date
    let kcal: Double
    let mealCount: Int
}

// MARK: - Errors

enum NutritionError: Error {
    case validation(String)
    case offline
    case saveFailed

    var message: String {
        switch self {
        case .validation(let text): return text
        case .offline: return "No internet connection"
        case .saveFailed: return "Your changes could not be saved."
        }
    }
}

// MARK: - Formatting, parsing and validation helpers

enum NutritionFormat {
    /// 8 -> "8", 4.7 -> "4.7"
    static func num(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == rounded.rounded() {
            return String(Int(rounded))
        }
        return String(format: "%.1f", rounded)
    }

    /// Up to 2 decimals without trailing zeros (used when converting portion units).
    static func exact(_ value: Double) -> String {
        var text = String(format: "%.2f", value)
        while text.contains(".") && (text.hasSuffix("0") || text.hasSuffix(".")) {
            text.removeLast()
        }
        return text
    }

    static func kcal(_ value: Double) -> String {
        let n = Int(value.rounded())
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return (formatter.string(from: NSNumber(value: n)) ?? String(n)) + " kcal"
    }

    static func macros(_ totals: NutritionTotals) -> String {
        "\(num(totals.protein)) g protein · \(num(totals.carbs)) g carbs · \(num(totals.fat)) g fat"
    }
}

enum NutritionParse {
    /// Parses "12", "12.5" or "12,5". Returns nil for empty or non-numeric text.
    static func number(_ text: String) -> Double? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }
}

enum NutritionRules {
    static func foodName(_ text: String) -> String? {
        let count = text.trimmingCharacters(in: .whitespacesAndNewlines).count
        return (count >= 2 && count <= 50) ? nil : "Food name must be 2-50 characters."
    }

    static func calories(_ text: String) -> String? {
        guard let v = NutritionParse.number(text), v >= 0, v <= 5000 else {
            return "Calories must be a number from 0 to 5000."
        }
        return nil
    }

    static func macro(_ text: String, label: String) -> String? {
        guard let v = NutritionParse.number(text), v >= 0 else {
            return "\(label) must be a number that is not negative."
        }
        return nil
    }

    static func portionGrams(_ grams: Double) -> String? {
        (grams > 0 && grams <= 5000) ? nil : "Portion must be greater than 0 and up to 5000 g."
    }
}

enum DayKey {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func string(from date: Date) -> String { formatter.string(from: date) }

    static func isFuture(_ date: Date) -> Bool {
        let cal = Calendar.current
        return cal.startOfDay(for: date) > cal.startOfDay(for: Date())
    }

    static func isToday(_ date: Date) -> Bool { Calendar.current.isDateInToday(date) }

    static func label(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

// MARK: - Fixed food list (foodList)

enum NutritionFoodList {
    private static func f(_ name: String, _ label: String, _ grams: Double,
                          _ kcal: Double, _ p: Double, _ c: Double, _ fat: Double) -> FoodItem {
        let slug = name.lowercased().replacingOccurrences(of: " ", with: "_")
        return FoodItem(id: "food_" + slug, name: name, servingLabel: label, servingGrams: grams,
                        kcal: kcal, protein: p, carbs: c, fat: fat, isCustom: false)
    }

    static let all: [FoodItem] = [
        // Breakfast & grains
        f("Rolled oats", "60 g", 60, 234, 8, 40, 4.7),
        f("Cooked oatmeal", "1 cup", 234, 154, 6, 27, 2.6),
        f("Overnight oats", "1 serving", 250, 320, 14, 45, 9),
        f("Whole wheat toast", "1 slice", 30, 80, 4, 14, 1),
        f("White bread", "1 slice", 30, 80, 2.7, 15, 1),
        f("Scrambled eggs", "2 eggs", 100, 182, 12, 2, 14),
        f("Boiled egg", "1 large", 50, 78, 6.3, 0.6, 5.3),
        f("White rice, cooked", "1 cup", 158, 205, 4.3, 45, 0.4),
        f("Brown rice, cooked", "1 cup", 195, 216, 5, 45, 1.8),
        f("Pasta, cooked", "1 cup", 140, 220, 8, 43, 1.3),
        f("Quinoa, cooked", "1 cup", 185, 222, 8, 39, 3.6),
        // Fruit
        f("Banana", "1 medium", 118, 105, 1.3, 27, 0.4),
        f("Apple", "1 medium", 182, 95, 0.5, 25, 0.3),
        f("Orange", "1 medium", 131, 62, 1.2, 15, 0.2),
        f("Strawberries", "1 cup", 150, 48, 1, 11, 0.5),
        f("Blueberries", "1 cup", 148, 84, 1.1, 21, 0.5),
        f("Grapes", "1 cup", 150, 104, 1.1, 27, 0.2),
        f("Dates", "1 date", 24, 66, 0.4, 18, 0),
        // Dairy
        f("Greek yogurt", "170 g", 170, 100, 17, 6, 0.7),
        f("Plain yogurt", "1 cup", 245, 150, 8.5, 11.4, 8),
        f("Whole milk", "1 cup", 244, 149, 7.7, 11.7, 8),
        f("Skim milk", "1 cup", 245, 83, 8.3, 12.2, 0.2),
        f("Cheddar cheese", "1 slice", 28, 113, 7, 0.4, 9.3),
        f("Cottage cheese", "1/2 cup", 113, 92, 12.4, 4.8, 2.6),
        // Protein
        f("Grilled chicken breast", "100 g", 100, 165, 31, 0, 3.6),
        f("Salmon fillet", "100 g", 100, 208, 20, 0, 13),
        f("Tuna, canned in water", "100 g", 100, 116, 26, 0, 0.8),
        f("Lean beef steak", "100 g", 100, 217, 26, 0, 12),
        f("Firm tofu", "100 g", 100, 144, 17, 3, 9),
        f("Lentils, cooked", "1 cup", 198, 230, 18, 40, 0.8),
        f("Chickpeas, cooked", "1 cup", 164, 269, 15, 45, 4.2),
        f("Black beans, cooked", "1 cup", 172, 227, 15, 41, 0.9),
        f("Falafel", "3 pieces", 51, 170, 6.7, 16, 9),
        // Vegetables
        f("Broccoli", "1 cup", 91, 31, 2.5, 6, 0.3),
        f("Mixed salad greens", "1 bowl", 100, 20, 1.5, 3.5, 0.2),
        f("Tomato", "1 medium", 123, 22, 1.1, 4.8, 0.2),
        f("Carrot", "1 medium", 61, 25, 0.6, 5.8, 0.1),
        f("Baked potato", "1 medium", 173, 161, 4.3, 37, 0.2),
        f("Sweet potato", "1 medium", 114, 103, 2.3, 24, 0.2),
        f("Avocado", "1/2 medium", 100, 160, 2, 8.5, 14.7),
        // Fats, snacks & other
        f("Olive oil", "1 tbsp", 14, 119, 0, 0, 13.5),
        f("Almonds", "28 g", 28, 164, 6, 6, 14),
        f("Peanut butter", "2 tbsp", 32, 190, 7, 7, 16),
        f("Hummus", "2 tbsp", 30, 70, 2.4, 4.2, 5.5),
        f("Dark chocolate", "28 g", 28, 170, 2.2, 13, 12),
        f("Granola bar", "1 bar", 42, 190, 3, 29, 7),
        f("Popcorn", "3 cups", 24, 93, 3, 19, 1.1),
        f("Pizza slice", "1 slice", 107, 285, 12, 36, 10)
    ]
}
