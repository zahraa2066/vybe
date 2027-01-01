import Foundation

enum FitnessLevel: String {
    case beginner = "Beginner"
    case intermediate = "Intermediate"
    case advanced = "Advanced"
}

/// A member linked to the coach. Later: coachLinks + users in Firestore.
struct CoachMember: Identifiable {
    let id: String
    var name: String
    var username: String
    var email: String
    var level: FitnessLevel
    var workoutsThisWeek: Int
    var weeklyGoal: Int
    var activeMinutes: Int
    var streakDays: Int?

    /// "Needs support" = no workouts this week (feature list rule).
    var needsSupport: Bool { workoutsThisWeek == 0 }
    var isActive: Bool { workoutsThisWeek > 0 }
    var goalProgress: Double { min(Double(workoutsThisWeek) / Double(max(weeklyGoal, 1)), 1) }

    var summary: String {
        if workoutsThisWeek == 0 { return "\(level.rawValue) · No workouts this week" }
        if let streakDays { return "\(level.rawValue) · \(streakDays)-day streak" }
        let noun = workoutsThisWeek == 1 ? "workout" : "workouts"
        return "\(level.rawValue) · \(workoutsThisWeek) \(noun) this week"
    }
}

// MARK: - Training plans

/// A plan the coach can assign. Later: trainingPlans/{id} in Firestore.
struct TrainingPlan: Identifiable {
    let id: String
    var name: String
    var level: FitnessLevel
    var weeks: Int
    var daysPerWeek: Int
    var summary: String
    /// One line for each workout, for example "Day 1 · Full body A: squats, push-ups, rows".
    var workouts: [String]

    var overview: String { "\(level.rawValue) · \(weeks) weeks · \(daysPerWeek) days a week" }
}

/// One plan given to one member, with an optional coach note. Later: planAssignments/{id}.
struct PlanAssignment: Identifiable, Codable {
    var id = UUID()
    var coachID: String = ""
    var planID: String
    var memberID: String
    var note: String
    var assignedAt: Date = .now
    var customWorkouts: [String]? = nil
}

// MARK: - Feedback

struct FeedbackReply: Identifiable, Codable {
    var id = UUID()
    var fromCoach: Bool
    var text: String
    var createdAt: Date = .now
}

/// A coach's feedback to one member, with the member's replies. Later: feedback/{id}/replies.
struct Feedback: Identifiable, Codable {
    var id = UUID()
    var coachID: String = ""
    var memberID: String
    var text: String
    var createdAt: Date = .now
    var replies: [FeedbackReply] = []
}

enum MemberFilter: CaseIterable, Identifiable {
    case all, active, needsSupport
    var id: Self { self }

    var title: String {
        switch self {
        case .all:          return "All members"
        case .active:       return "Active"
        case .needsSupport: return "Needs support"
        }
    }
}

// MARK: - Sample data (replaced by Firestore later)

extension CoachMember {
    static let samples: [CoachMember] = [
        CoachMember(id: "alex", name: "Alex Morgan", username: "alexm", email: "alex@vybe.app",
                    level: .beginner, workoutsThisWeek: 4, weeklyGoal: 5, activeMinutes: 120),
        CoachMember(id: "sarah", name: "Sarah Lee", username: "sarahl", email: "sarah@vybe.app",
                    level: .intermediate, workoutsThisWeek: 3, weeklyGoal: 4, activeMinutes: 95),
        CoachMember(id: "mia", name: "Mia James", username: "miaj", email: "mia@vybe.app",
                    level: .beginner, workoutsThisWeek: 2, weeklyGoal: 4, activeMinutes: 60),
        CoachMember(id: "sam", name: "Sam Rivera", username: "samr", email: "sam@vybe.app",
                    level: .intermediate, workoutsThisWeek: 5, weeklyGoal: 5, activeMinutes: 180,
                    streakDays: 5),
        CoachMember(id: "jordan", name: "Jordan Taylor", username: "jordant", email: "jordan@vybe.app",
                    level: .beginner, workoutsThisWeek: 0, weeklyGoal: 3, activeMinutes: 0)
    ]
}

extension TrainingPlan {
    static let samples: [TrainingPlan] = [
        TrainingPlan(id: "full-body", name: "Full Body Basics", level: .beginner, weeks: 4, daysPerWeek: 3,
                     summary: "Learn the main movements with light weights and plenty of rest.",
                     workouts: ["Day 1 · Full body A: squats, push-ups, rows (3 x 10)",
                                "Day 2 · Full body B: lunges, shoulder press, planks (3 x 10)",
                                "Day 3 · Full body C: deadlifts, dips, bike intervals (3 x 8)"]),
        TrainingPlan(id: "strength-builder", name: "Strength Builder", level: .intermediate, weeks: 8, daysPerWeek: 4,
                     summary: "Progressive overload on the big lifts for steady strength gains.",
                     workouts: ["Day 1 · Lower: back squat, Romanian deadlift (4 x 6)",
                                "Day 2 · Upper push: bench press, overhead press (4 x 6)",
                                "Day 3 · Lower: front squat, hip thrust (4 x 8)",
                                "Day 4 · Upper pull: pull-ups, barbell row (4 x 8)"]),
        TrainingPlan(id: "cardio-starter", name: "Cardio Starter", level: .beginner, weeks: 6, daysPerWeek: 3,
                     summary: "Build your base with easy runs and short intervals.",
                     workouts: ["Day 1 · Easy run: 20 minutes at a talking pace",
                                "Day 2 · Intervals: 8 x 1 minute fast, 1 minute slow",
                                "Day 3 · Long walk or jog: 30 minutes"]),
        TrainingPlan(id: "mobility", name: "Mobility & Recovery", level: .beginner, weeks: 4, daysPerWeek: 2,
                     summary: "Gentle sessions that loosen tight areas and help you recover.",
                     workouts: ["Day 1 · Hips and hamstrings: 25 minutes of stretching",
                                "Day 2 · Shoulders and back: foam rolling and yoga flow"])
    ]
}

extension Feedback {
    static var samples: [Feedback] {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
        let hoursAgo = Calendar.current.date(byAdding: .hour, value: -3, to: .now) ?? .now
        return [Feedback(memberID: "sarah",
                         text: "Great consistency this week. Try adding one more set to your squats.",
                         createdAt: yesterday,
                         replies: [FeedbackReply(fromCoach: false,
                                                 text: "Thanks coach! I'll add the extra set on Friday.",
                                                 createdAt: hoursAgo)])]
    }
}
