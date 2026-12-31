import Foundation
import Combine
import SwiftUI

// MARK: - Workout data
// Save the workouts on the device for now.
// Firebase can be added later.

@MainActor
final class WorkoutStore: ObservableObject {
    @Published private(set) var workouts: [WorkoutSession] = []
    @Published private(set) var earnedBadges: [EarnedBadge] = []

    // Default weight used for the calorie calculation.
    @Published var profileWeightKg: Double = 70

    private let workoutsKey = "vybe.workouts.v1"
    private let badgesKey = "vybe.badges.v1"

    init() {
        loadLocalData()
    }

    func saveWorkout(_ workout: WorkoutSession) {
        workouts.insert(workout, at: 0)
        FirebaseSync.upload(workout, id: workout.id, folder: "workouts")
        persist()
        checkAndAwardAutomaticBadges()
    }

    func deleteWorkout(id: UUID) {
        workouts.removeAll { $0.id == id }
        FirebaseSync.delete(id: id, folder: "workouts")
        // Keep badges that the user already earned.
        persist()
    }

    func updateWorkout(_ updated: WorkoutSession) {
        guard let index = workouts.firstIndex(where: { $0.id == updated.id }) else { return }
        workouts[index] = updated
        persist()
    }

    // Other features can use this function too.
    func awardBadge(badgeId: String) {
        guard VYBECatalog.badges.contains(where: { $0.id == badgeId }) else { return }
        guard !earnedBadges.contains(where: { $0.id == badgeId }) else { return }
        earnedBadges.append(EarnedBadge(id: badgeId, earnedAt: Date()))
        persist()
        // A notification can be added here later.
    }

    // Save a session in the workout history.
    func saveWorkout(
        type: WorkoutType,
        source: String,
        startedAt: Date,
        durationMin: Int,
        exercises: [ExerciseLog] = [],
        notes: String = "",
        userId: String = "CURRENT_USER"
    ) {
        let calories = estimateCalories(type: type, durationMin: durationMin)
        let workout = WorkoutSession(
            userId: userId,
            type: type,
            source: source,
            startedAt: startedAt,
            durationMin: durationMin,
            exercises: exercises,
            caloriesEst: calories,
            notes: notes
        )
        saveWorkout(workout)
    }

    // Estimate calories using the MET formula.
    func estimateCalories(type: WorkoutType, durationMin: Int) -> Int {
        let value = type.metValue * 3.5 * profileWeightKg / 200 * Double(durationMin)
        return max(0, Int(value.rounded()))
    }

    var workoutsThisWeek: [WorkoutSession] {
        let calendar = Calendar.current
        return workouts.filter { calendar.isDate($0.startedAt, equalTo: Date(), toGranularity: .weekOfYear) }
    }

    var minutesThisWeek: Int {
        workoutsThisWeek.reduce(0) { $0 + $1.durationMin }
    }

    func progress(for badgeId: String) -> Int {
        badgeId.hasSuffix("Streak") ? currentWorkoutStreak() : workouts.count
    }

    private func checkAndAwardAutomaticBadges() {
        if workouts.count >= 1 { awardBadge(badgeId: "firstWorkout") }
        if workouts.count >= 10 { awardBadge(badgeId: "tenWorkouts") }

        let streak = currentWorkoutStreak()
        if streak >= 3 { awardBadge(badgeId: "threeDayStreak") }
        if streak >= 7 { awardBadge(badgeId: "sevenDayStreak") }
    }

    // Count the days in a row that have a workout.
    private func currentWorkoutStreak() -> Int {
        let calendar = Calendar.current
        let uniqueDays = Set(workouts.map { calendar.startOfDay(for: $0.startedAt) })
        var day = calendar.startOfDay(for: Date())
        if !uniqueDays.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day),
                  uniqueDays.contains(yesterday) else { return 0 }
            day = yesterday
        }

        var count = 0
        while uniqueDays.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    private func persist() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(workouts) {
            UserDefaults.standard.set(data, forKey: workoutsKey)
        }
        if let data = try? encoder.encode(earnedBadges) {
            UserDefaults.standard.set(data, forKey: badgesKey)
        }
    }

    private func loadLocalData() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: workoutsKey),
           let saved = try? decoder.decode([WorkoutSession].self, from: data) {
            workouts = saved
        }
        if let data = UserDefaults.standard.data(forKey: badgesKey),
           let saved = try? decoder.decode([EarnedBadge].self, from: data) {
            earnedBadges = saved
        }
    }
}
