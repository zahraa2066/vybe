//
//  NutritionComponents.swift
//  MyApp
//
//  Feature 5: shared building blocks (styled with the VYBE theme colors).
//
import SwiftUI
import Combine

extension Color {
    /// Selected chip / pill background from the design (soft sage-tan).
    static let vybeChip = Color(red: 0.82, green: 0.82, blue: 0.76)
}

// MARK: - Save handling (validation messages, Retry, offline)

struct SaveFailure: Identifiable {
    let id = UUID()
    let message: String
    let retry: () -> Void
}

@MainActor
final class SaveGuard: ObservableObject {
    @Published var failure: SaveFailure?
    @Published var validationMessage: String?

    /// Runs a throwing save. Validation problems show inline; offline and
    /// failed saves show an alert with Retry.
    func run(_ work: @escaping () throws -> Void, onSuccess: @escaping () -> Void = {}) {
        validationMessage = nil
        do {
            try work()
            onSuccess()
        } catch let error as NutritionError {
            switch error {
            case .validation(let text):
                validationMessage = text
            case .offline, .saveFailed:
                failure = SaveFailure(message: error.message) { [weak self] in
                    self?.run(work, onSuccess: onSuccess)
                }
            }
        } catch {
            failure = SaveFailure(message: "Something went wrong. Please try again.") { [weak self] in
                self?.run(work, onSuccess: onSuccess)
            }
        }
    }
}

extension View {
    func saveFailureAlert(_ failure: Binding<SaveFailure?>) -> some View {
        alert(
            failure.wrappedValue?.message == "No internet connection" ? "No internet connection" : "Couldn't save",
            isPresented: Binding(
                get: { failure.wrappedValue != nil },
                set: { if !$0 { failure.wrappedValue = nil } }
            )
        ) {
            Button("Retry") {
                let current = failure.wrappedValue
                failure.wrappedValue = nil
                current?.retry()
            }
            Button("Cancel", role: .cancel) {
                failure.wrappedValue = nil
            }
        } message: {
            Text(failure.wrappedValue?.message ?? "")
        }
    }
}

// MARK: - Layout pieces

struct NutriHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(.vybePrimary)
            Text(subtitle)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct NutriSectionTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.headline)
            .foregroundColor(.vybePrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct NutriPrimaryButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.vybePrimary.opacity(enabled ? 1 : 0.4))
                .cornerRadius(16)
        }
        .disabled(!enabled)
    }
}

struct NutriSecondaryButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon) }
                Text(title).font(.subheadline).fontWeight(.semibold)
            }
            .foregroundColor(.vybePrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color.vybeChip)
            .cornerRadius(12)
        }
    }
}

struct NutriErrorText: View {
    let text: String?

    var body: some View {
        if let text {
            Text(text)
                .font(.footnote)
                .foregroundColor(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct NutriOfflineBanner: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.slash")
            Text("No internet connection")
                .fontWeight(.semibold)
        }
        .font(.footnote)
        .foregroundColor(.vybePrimary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.vybeChip)
        .cornerRadius(12)
    }
}

/// Dark-green card with calories and macros (Log Meal design).
struct NutriMacroCard: View {
    let totals: NutritionTotals

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(NutritionFormat.kcal(totals.kcal))
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(.white)
            Text("Protein \(NutritionFormat.num(totals.protein)) g  ·  Carbs \(NutritionFormat.num(totals.carbs)) g  ·  Fat \(NutritionFormat.num(totals.fat)) g")
                .font(.footnote)
                .foregroundColor(.white.opacity(0.9))
            Text("Estimate")
                .font(.caption2)
                .foregroundColor(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.vybePrimary)
        .cornerRadius(16)
    }
}

struct NutriMealTypePicker: View {
    @Binding var selection: MealType

    var body: some View {
        HStack(spacing: 8) {
            ForEach(MealType.allCases) { type in
                Button {
                    selection = type
                } label: {
                    Text(type.rawValue)
                        .font(.footnote)
                        .fontWeight(.medium)
                        .foregroundColor(.vybePrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(selection == type ? Color.vybeChip : Color.vybeCard)
                        .cornerRadius(10)
                }
            }
        }
    }
}

struct NutriFoodRow: View {
    let food: FoodItem

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "fork.knife")
                .font(.title3)
                .foregroundColor(.vybePrimary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(food.name)
                        .font(.headline)
                        .foregroundColor(.primary)
                    if food.isCustom {
                        Text("Custom")
                            .font(.caption2)
                            .foregroundColor(.vybePrimary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.vybeChip)
                            .cornerRadius(6)
                    }
                }
                Text(food.summary)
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
}

// MARK: - Portion drafting (shared by Log Meal and the plan builder)

enum PortionUnit: String, CaseIterable, Identifiable {
    case grams = "Grams"
    case servings = "Servings"

    var id: String { rawValue }
}

struct DraftFood: Identifiable {
    let id = UUID()
    var food: FoodItem
    var unit: PortionUnit = .grams
    var text: String

    init(food: FoodItem) {
        self.food = food
        self.text = NutritionFormat.exact(food.servingGrams)
    }

    /// Rebuilds a draft from an already-scaled food (used when editing a plan).
    init(logged: LoggedFood) {
        self.food = FoodItem(
            id: "plan_" + logged.id,
            name: logged.name,
            servingLabel: NutritionFormat.num(logged.portion) + " g",
            servingGrams: logged.portion,
            kcal: logged.kcal,
            protein: logged.protein,
            carbs: logged.carbs,
            fat: logged.fat
        )
        self.text = NutritionFormat.exact(logged.portion)
    }

    var amount: Double? { NutritionParse.number(text) }

    var grams: Double? {
        guard let amount else { return nil }
        return unit == .grams ? amount : amount * food.servingGrams
    }

    var error: String? {
        guard let grams else { return "Enter a portion greater than 0 and up to 5000 g." }
        return NutritionRules.portionGrams(grams)
    }

    var logged: LoggedFood? {
        guard error == nil, let grams else { return nil }
        return food.logged(grams: grams)
    }

    mutating func switchUnit(to newUnit: PortionUnit) {
        guard newUnit != unit else { return }
        if let g = grams {
            text = NutritionFormat.exact(newUnit == .grams ? g : g / max(food.servingGrams, 0.0001))
        }
        unit = newUnit
    }
}

struct NutriDraftFoodCard: View {
    @Binding var draft: DraftFood
    var onRemove: () -> Void

    private var unitBinding: Binding<PortionUnit> {
        Binding(get: { draft.unit }, set: { draft.switchUnit(to: $0) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Image(systemName: "fork.knife")
                    .font(.title3)
                    .foregroundColor(.vybePrimary)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(draft.food.name)
                        .font(.headline)
                    Text(draft.food.summary)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(action: onRemove) {
                    Image(systemName: "trash")
                        .foregroundColor(.secondary)
                }
                .accessibilityLabel("Remove \(draft.food.name)")
            }

            Text("Portion size")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.vybePrimary)

            HStack(spacing: 10) {
                TextField("Portion", text: $draft.text)
                    .keyboardType(.decimalPad)
                    .padding(14)
                    .background(Color.vybeInputBg)
                    .cornerRadius(12)
                Picker("Unit", selection: unitBinding) {
                    ForEach(PortionUnit.allCases) { unit in
                        Text(unit.rawValue).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
            }

            if let grams = draft.grams, draft.error == nil {
                let servings = grams / max(draft.food.servingGrams, 0.0001)
                Text("\(NutritionFormat.num(grams)) g · \(NutritionFormat.exact(servings)) serving\(abs(servings - 1) < 0.005 ? "" : "s")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            NutriErrorText(text: draft.error)

            if let logged = draft.logged {
                NutriMacroCard(totals: NutritionTotals(items: [logged]))
            }
        }
        .padding()
        .background(Color.vybeCard)
        .cornerRadius(16)
    }
}

// MARK: - Notifications

struct NutriNotificationsView: View {
    @EnvironmentObject private var store: NutritionStore

    private var items: [NutritionNotification] {
        store.notifications(for: store.currentRecipientId)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                NutriHeader(title: "Notifications", subtitle: "Requests, plans and advice.")

                if items.isEmpty {
                    Text("You’re all caught up on the latest.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 30)
                }

                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(item.title)
                                .font(.headline)
                            Spacer()
                            if !item.read {
                                Circle().fill(Color.vybePrimary).frame(width: 8, height: 8)
                            }
                        }
                        Text(item.message)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Text(item.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color.vybeCard)
                    .cornerRadius(16)
                }
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.markAllRead(for: store.currentRecipientId)
        }
    }
}
