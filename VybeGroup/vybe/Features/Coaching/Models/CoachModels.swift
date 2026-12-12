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
    var planName: String?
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
                    level: .beginner, workoutsThisWeek: 4, weeklyGoal: 5, activeMinutes: 120,
                    planName: "Full Body Basics"),
        CoachMember(id: "sarah", name: "Sarah Lee", username: "sarahl", email: "sarah@vybe.app",
                    level: .intermediate, workoutsThisWeek: 3, weeklyGoal: 4, activeMinutes: 95,
                    planName: "Strength Builder"),
        CoachMember(id: "mia", name: "Mia James", username: "miaj", email: "mia@vybe.app",
                    level: .beginner, workoutsThisWeek: 2, weeklyGoal: 4, activeMinutes: 60,
                    planName: "Full Body Basics"),
        CoachMember(id: "sam", name: "Sam Rivera", username: "samr", email: "sam@vybe.app",
                    level: .intermediate, workoutsThisWeek: 5, weeklyGoal: 5, activeMinutes: 180,
                    planName: "Strength Builder", streakDays: 5),
        CoachMember(id: "jordan", name: "Jordan Taylor", username: "jordant", email: "jordan@vybe.app",
                    level: .beginner, workoutsThisWeek: 0, weeklyGoal: 3, activeMinutes: 0,
                    planName: nil)
    ]
}
