//
//  GroupModels.swift
//  vybe
//
//  Created by fatema on 05/12/2026.
//

import Foundation

enum Interest: String, CaseIterable, Identifiable, Codable {
    case running = "Running"
    case strength = "Strength"
    case yoga = "Yoga"
    case nutrition = "Nutrition"
    var id: String { rawValue }
}

/// Public: anyone can join. Private: request or invite only.
enum GroupType: String, CaseIterable, Identifiable, Codable {
    case publicGroup = "Public"
    case privateGroup = "Private"
    var id: String { rawValue }
}

/// What the current member's relationship to a group is.
enum MembershipStatus {
    case notJoined, requested, declined, member
}

/// The kinds of activity a group or an event can include.
enum EventActivity: String, CaseIterable, Identifiable, Codable {
    case warmUp = "Warm-up"
    case cardio = "Cardio"
    case strength = "Strength"
    case stretching = "Stretching"
    case social = "Social"
    case skills = "Skills & drills"
    var id: String { rawValue }
}

/// One part of an event with its own time, for example "2:00 to 3:00 PM: Warm-up".
struct EventSegment: Identifiable, Codable {
    var id = UUID()
    var activity: EventActivity
    var start: Date
    var end: Date
    var note: String = ""
}

struct GroupEvent: Identifiable, Codable {
    var id = UUID()
    var title: String
    var date: Date
    var place: String
    var goingIDs: Set<String>
    /// What the event is about.
    var details: String = ""
    var activities: [EventActivity] = []
    /// What a member should bring, for example "Water bottle, towel".
    var whatToBring: String = ""
    /// When the event ends. Events made before this was added end one hour after they start.
    var endDate: Date? = nil
    /// The timeline of the event, part by part.
    var schedule: [EventSegment] = []

    var endsAt: Date { endDate ?? date.addingTimeInterval(3600) }
}

struct GroupMember: Identifiable, Codable {
    var id = UUID()
    var memberID: String
    var name: String
    var detail: String
    /// Sample workout data. Later this comes from Feature 3 (workout tracking).
    var workoutsThisWeek = 0
    var weeklyGoal = 3
}

/// Numbers shown on the Group Analytics screen.
struct GroupAnalytics {
    let totalWorkouts: Int
    let activeMembers: Int
    let rosterCount: Int
    /// Group average of (workouts / weekly goal), each capped at 100%.
    let goalCompletion: Double
    /// Monday to Sunday.
    let byDay: [Int]

    var hasData: Bool { totalWorkouts > 0 }
}

/// Named FitnessGroup so it doesn't clash with SwiftUI's `Group`.
/// Mirrors the Firestore document groups/{id}.
struct SoloActivity: Identifiable, Codable {
    var id = UUID()
    var title: String
    var required: Bool
    var instructions: String = ""
    var completedIDs: Set<String> = []
    var deadline: Date? = nil
}

struct FitnessGroup: Identifiable, Codable {
    var id = UUID()
    var coachID: String
    var coachName: String
    var name: String
    var description: String
    var interests: [Interest]
    var type: GroupType
    var memberCount: Int
    var roster: [GroupMember] = []
    var events: [GroupEvent] = []
    /// Workouts logged by members for each day of this week (Mon to Sun). Sample data for now.
    var workoutsByDay: [Int] = [0, 0, 0, 0, 0, 0, 0]
    /// What the group usually does, what to bring, and when it meets.
    var activities: [EventActivity] = []
    var whatToBring: String = ""
    var meetingSchedule: String = ""

    var meetingDate: Date? = nil
    var location: String = ""
    var guide: String = ""
    var plan: String = ""
    var soloActivities: [SoloActivity] = []
    var interestText: String { interests.map(\.rawValue).joined(separator: ", ") }
}

// MARK: - Sample data (replaced by Firestore later)

extension FitnessGroup {
    static var samples: [FitnessGroup] {
        let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
        func at(_ minutes: Int) -> Date { nextWeek.addingTimeInterval(Double(minutes) * 60) }

        // The current member (Alex) is not in the sample roster: they appear after joining.
        let roster = [
            GroupMember(memberID: "member-sarah", name: "Sarah Lee", detail: "Intermediate · 3 workouts this week",
                        workoutsThisWeek: 3, weeklyGoal: 4),
            GroupMember(memberID: "member-mia", name: "Mia James", detail: "Beginner · 2 workouts this week",
                        workoutsThisWeek: 2, weeklyGoal: 4),
            GroupMember(memberID: "member-sam", name: "Sam Rivera", detail: "Intermediate · 5-day streak",
                        workoutsThisWeek: 5, weeklyGoal: 5)
        ]
        let week = [1, 2, 0, 3, 1, 2, 1]   // adds up to the 10 workouts above

        let saturdayRun = GroupEvent(
            title: "Saturday Social 5K", date: nextWeek,
            place: "Riverside Park · All paces",
            goingIDs: Set((1...18).map { "m\($0)" }),
            details: "An easy-paced 5K loop, then coffee together.",
            activities: [.warmUp, .cardio, .social],
            whatToBring: "Water bottle, running shoes, a small towel",
            endDate: at(90),
            schedule: [
                EventSegment(activity: .warmUp, start: at(0), end: at(20), note: "Easy jog and dynamic stretches"),
                EventSegment(activity: .cardio, start: at(20), end: at(70), note: "The 5K loop at your own pace"),
                EventSegment(activity: .social, start: at(70), end: at(90), note: "Coffee and a cool-down chat")
            ])

        return [
            FitnessGroup(coachID: "coach-me", coachName: "Maya Chen",
                         name: "Weekend Run Club",
                         description: "Easy miles and good company. All paces welcome.",
                         interests: [.running], type: .publicGroup, memberCount: 128, roster: roster,
                         events: [saturdayRun], workoutsByDay: week,
                         activities: [.warmUp, .cardio, .social],
                         whatToBring: "Water bottle and running shoes",
                         meetingSchedule: "Saturdays · 7:00 to 8:30 AM"),
            FitnessGroup(coachID: "coach-me", coachName: "Maya Chen",
                         name: "Move Together",
                         description: "A friendly community for weekly challenges and steady progress.",
                         interests: [.running, .strength], type: .publicGroup, memberCount: 24, roster: roster,
                         workoutsByDay: week,
                         activities: [.cardio, .strength],
                         whatToBring: "Water bottle and a towel",
                         meetingSchedule: "Wednesdays · 6:00 to 7:00 PM"),
            FitnessGroup(coachID: "coach-me", coachName: "Maya Chen",
                         name: "Strength Club",
                         description: "Build confidence with coached strength sessions.",
                         interests: [.strength], type: .privateGroup, memberCount: 8, roster: roster,
                         workoutsByDay: week,
                         activities: [.strength, .stretching],
                         whatToBring: "Gloves, towel and water",
                         meetingSchedule: "Mondays and Thursdays · 5:30 to 6:30 PM"),
            FitnessGroup(coachID: "coach-jordan", coachName: "Jordan Brooks",
                         name: "Stronger Together",
                         description: "Build confidence, one session at a time.",
                         interests: [.strength], type: .privateGroup, memberCount: 64),
            FitnessGroup(coachID: "coach-elena", coachName: "Elena Rossi",
                         name: "The Mindful Collective",
                         description: "Make space for movement, breath and balance.",
                         interests: [.yoga], type: .publicGroup, memberCount: 92,
                         activities: [.stretching],
                         whatToBring: "A yoga mat",
                         meetingSchedule: "Sundays · 8:00 AM")
        ]
    }
}
