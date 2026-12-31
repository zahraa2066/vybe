import Foundation
import CoreLocation
import Combine

// MARK: - Workout and badge models
// These models are saved locally for now.

enum WorkoutType: String, Codable, CaseIterable, Identifiable {
    case strength = "Strength"
    case cardio = "Cardio"
    case yoga = "Yoga"
    case walking = "Walking"
    case cycling = "Cycling"
    case hiit = "HIIT"

    var id: String { rawValue }

    // Name shown in the app.
    var displayName: String {
        switch self {
        case .strength: return "Strength"
        case .cardio: return "Cardio"
        case .yoga: return "Yoga"
        case .walking, .cycling, .hiit: return rawValue
        }
    }

    var hint: String {
        switch self {
        case .strength: return "Lifting or bodyweight. Add at least one set."
        case .cardio: return "Indoor cardio such as treadmill or rowing."
        case .yoga: return "Stretching, balance and breathing."
        case .walking: return "A walk without GPS."
        case .cycling: return "Bike or indoor cycling."
        case .hiit: return "Short hard intervals with rest."
        }
    }

    // MET is used to estimate the calories.
    var metValue: Double {
        switch self {
        case .strength: return 5.0
        case .cardio: return 7.0
        case .yoga: return 3.0
        case .walking: return 3.5
        case .cycling: return 6.8
        case .hiit: return 8.0
        }
    }
}

struct ExerciseSet: Codable, Identifiable {
    var id = UUID()
    var reps: Int
    var weightKg: Double
}

struct ExerciseLog: Codable, Identifiable {
    var id = UUID()
    var name: String
    var sets: [ExerciseSet]
}

struct WorkoutSession: Codable, Identifiable {
    var id = UUID()
    var userId: String
    var type: WorkoutType
    var source: String
    var startedAt: Date
    var durationMin: Int
    var exercises: [ExerciseLog]
    var caloriesEst: Int
    var notes: String

    var totalSets: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }
}

struct BadgeDefinition: Identifiable {
    let id: String
    let name: String
    let displayName: String
    let requirement: String
    let target: Int
}

struct EarnedBadge: Codable, Identifiable {
    var id: String
    var earnedAt: Date
}

enum VYBECatalog {
    static let exercises = [
        "Squat", "Push-up", "Lunge", "Deadlift",
        "Bench Press", "Shoulder Press", "Plank", "Bicep Curl",
        "Tricep Dip", "Pull-up", "Lat Pulldown", "Seated Row",
        "Leg Press", "Glute Bridge", "Calf Raise", "Crunch"
    ]

    static let badges: [BadgeDefinition] = [
        .init(id: "firstWorkout", name: "First Workout", displayName: "First Workout", requirement: "Complete your first workout", target: 1),
        .init(id: "threeDayStreak", name: "3-Day Streak", displayName: "3-Day Streak", requirement: "Work out on 3 consecutive days", target: 3),
        .init(id: "sevenDayStreak", name: "7-Day Streak", displayName: "7-Day Streak", requirement: "Work out on 7 consecutive days", target: 7),
        .init(id: "tenWorkouts", name: "10 Workouts", displayName: "10 Workouts", requirement: "Complete 10 workouts", target: 10),
        .init(id: "challengeStar", name: "Challenge Star", displayName: "Challenge Star", requirement: "Complete a challenge", target: 1)
    ]
}
