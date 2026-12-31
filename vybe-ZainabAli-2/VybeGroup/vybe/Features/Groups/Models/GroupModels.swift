//
//  GroupModels.swift
//  vybe
//
//  Created by fatema on 05/12/2026.
//

import Foundation

enum Interest: String, CaseIterable, Identifiable {
    case running = "Running"
    case strength = "Strength"
    case yoga = "Yoga"
    case nutrition = "Nutrition"
    var id: String { rawValue }
}

/// Public: anyone can join. Private: request or invite only.
enum GroupType: String, CaseIterable, Identifiable {
    case publicGroup = "Public"
    case privateGroup = "Private"
    var id: String { rawValue }
}

/// What the current member's relationship to a group is.
enum MembershipStatus {
    case notJoined, requested, declined, member
}

struct GroupEvent: Identifiable {
    var id = UUID()
    var title: String
    var date: Date
    var place: String
    var goingIDs: Set<String>
}

struct GroupMember: Identifiable {
    var id = UUID()
    var memberID: String
    var name: String
    var detail: String
}

/// Named FitnessGroup so it doesn't clash with SwiftUI's `Group`.
/// Mirrors the Firestore document groups/{id}.
struct FitnessGroup: Identifiable {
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

    var interestText: String { interests.map(\.rawValue).joined(separator: ", ") }
}

// MARK: - Sample data (replaced by Firestore later)

extension FitnessGroup {
    static var samples: [FitnessGroup] {
        let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
        // The current member (Alex) is not in the sample roster: they appear after joining.
        let roster = [
            GroupMember(memberID: "member-sarah", name: "Sarah Lee", detail: "Intermediate · 3 workouts this week"),
            GroupMember(memberID: "member-mia", name: "Mia James", detail: "Beginner · 2 workouts this week"),
            GroupMember(memberID: "member-sam", name: "Sam Rivera", detail: "Intermediate · 5-day streak")
        ]
        return [
            FitnessGroup(coachID: "coach-me", coachName: "Maya Chen",
                         name: "Weekend Run Club",
                         description: "Easy miles and good company. All paces welcome.",
                         interests: [.running], type: .publicGroup, memberCount: 128, roster: roster,
                         events: [GroupEvent(title: "Saturday Social 5K", date: nextWeek,
                                             place: "Riverside Park · All paces",
                                             goingIDs: Set((1...18).map { "m\($0)" }))]),
            FitnessGroup(coachID: "coach-me", coachName: "Maya Chen",
                         name: "Move Together",
                         description: "A friendly community for weekly challenges and steady progress.",
                         interests: [.running, .strength], type: .publicGroup, memberCount: 24, roster: roster),
            FitnessGroup(coachID: "coach-me", coachName: "Maya Chen",
                         name: "Strength Club",
                         description: "Build confidence with coached strength sessions.",
                         interests: [.strength], type: .privateGroup, memberCount: 8, roster: roster),
            FitnessGroup(coachID: "coach-jordan", coachName: "Jordan Brooks",
                         name: "Stronger Together",
                         description: "Build confidence, one session at a time.",
                         interests: [.strength], type: .privateGroup, memberCount: 64),
            FitnessGroup(coachID: "coach-elena", coachName: "Elena Rossi",
                         name: "The Mindful Collective",
                         description: "Make space for movement, breath and balance.",
                         interests: [.yoga], type: .publicGroup, memberCount: 92)
        ]
    }
}
