import Foundation
import Observation

enum GroupError: LocalizedError {
    case alreadyJoined

    var errorDescription: String? {
        "You have already joined or requested this group."
    }
}

enum GroupManageError: LocalizedError {
    case invalidName, duplicateName, noInterest
    case noMemberFound, alreadyInGroup, notYourGroup
    case invalidEvent(String)

    var errorDescription: String? {
        switch self {
        case .invalidName: return "The group name must be 3 to 40 characters."
        case .duplicateName: return "You already have a group with this name."
        case .noInterest: return "Pick at least one interest."
        case .noMemberFound: return "No member found."
        case .alreadyInGroup: return "This member is already in the group."
        case .notYourGroup: return "Only the coach who leads this group can do that."
        case .invalidEvent(let message): return message
        }
    }
}

/// A member the coach can invite (later: the users collection in Firestore).
struct DirectoryMember: Identifiable {
    let id: String
    let name: String
    let username: String
    let email: String
}

/// In-memory data and rules for Feature 7: member side and coach side.
/// Later, the same functions will read/write Firestore (groups, groups/{id}/members, events).
@Observable
final class GroupStore {
    // Provided by Feature 1 (login session) later.
    let currentMemberID = "member-alex"
    let currentMemberName = "Alex Morgan"
    let currentCoachID = "coach-me"
    let currentCoachName = "Maya Chen"

    /// In-app notices. Stand-in for Feature 1's createNotification.
    let notices: NoticeCenter

    let directory: [DirectoryMember] = [
        DirectoryMember(id: "member-alex", name: "Alex Morgan", username: "alexm", email: "alex@vybe.app"),
        DirectoryMember(id: "member-noor", name: "Noor Hassan", username: "noorh", email: "noor@vybe.app"),
        DirectoryMember(id: "member-layla", name: "Layla Ahmed", username: "laylaa", email: "layla@vybe.app"),
        DirectoryMember(id: "member-omar", name: "Omar Khalid", username: "omark", email: "omar@vybe.app"),
        DirectoryMember(id: "member-jordan", name: "Jordan Taylor", username: "jordant", email: "jordan@vybe.app")
    ]

    var groups: [FitnessGroup]
    private(set) var membership: [UUID: MembershipStatus] = [:]
    private(set) var requests: [JoinRequest] = []

    struct Invitation: Identifiable {
        var id = UUID()
        var groupID: UUID
        var person: DirectoryMember
    }
    private(set) var invitations: [Invitation] = []

    func respond(to invite: Invitation, accept: Bool) {
        guard invitations.contains(where: { $0.id == invite.id }), invite.person.id == currentMemberID else { return }
        invitations.removeAll { $0.id == invite.id }
        guard accept, let group = group(withID: invite.groupID) else { return }
        guard !group.roster.contains(where: { $0.memberID == invite.person.id }) else { return }
        update(group) { g in
            g.memberCount += 1
            Self.addToRoster(memberID: invite.person.id, name: invite.person.name, in: &g)
        }
        membership[group.id] = .member
        requests.removeAll { $0.groupID == group.id && $0.memberID == invite.person.id }
    }

    func toggleActivity(_ activity: SoloActivity, in group: FitnessGroup) {
        guard status(of: group) == .member else { return }
        update(group) { g in
            guard let i = g.soloActivities.firstIndex(where: { $0.id == activity.id }) else { return }
            if g.soloActivities[i].completedIDs.contains(currentMemberID) {
                g.soloActivities[i].completedIDs.remove(currentMemberID)
            } else { g.soloActivities[i].completedIDs.insert(currentMemberID) }
        }
    }

    func addActivity(_ title: String, required: Bool, instructions: String = "", to group: FitnessGroup) {
        guard group.coachID == currentCoachID, !title.trimmed.isEmpty else { return }
        update(group) { $0.soloActivities.append(SoloActivity(title: title.trimmed, required: required, instructions: instructions.trimmed)) }
    }

    var customWorkoutLibrary: [SoloActivity] = []

    var workoutLibrary: [SoloActivity] {
        var seen = Set<String>()
        return (groups.flatMap { $0.soloActivities } + customWorkoutLibrary).filter {
            seen.insert($0.title.lowercased() + "|" + $0.instructions).inserted
        }
    }

    func rememberWorkout(_ activity: SoloActivity) {
        if !customWorkoutLibrary.contains(where: { $0.title == activity.title && $0.instructions == activity.instructions }) {
            var template = activity
            template.id = UUID()
            template.completedIDs = []
            customWorkoutLibrary.append(template)
        }
    }

    func saveWorkout(_ activity: SoloActivity, to group: FitnessGroup) {
        guard group.coachID == currentCoachID else { return }
        rememberWorkout(activity)
        update(group) { g in
            if let i = g.soloActivities.firstIndex(where: { $0.id == activity.id }) {
                var revised = activity
                revised.completedIDs = g.soloActivities[i].completedIDs
                g.soloActivities[i] = revised
            } else { g.soloActivities.append(activity) }
        }
    }

    func removeWorkout(_ activity: SoloActivity, from group: FitnessGroup) {
        guard group.coachID == currentCoachID else { return }
        update(group) { $0.soloActivities.removeAll { $0.id == activity.id } }
    }

    func updateGuide(_ group: FitnessGroup, plan: String, guide: String) {
        guard group.coachID == currentCoachID else { return }
        update(group) { $0.plan = plan; $0.guide = guide }
    }

    init(notices: NoticeCenter = NoticeCenter()) {
        self.notices = notices
        let samples = FitnessGroup.samples
        groups = samples.map { original in
            var g = original
            if g.events.isEmpty {
                g.events = [GroupEvent(title: "\(g.name) community session", date: Date.now.addingTimeInterval(604800), place: "Location to be confirmed", goingIDs: [], details: "Sample group session", activities: g.activities, whatToBring: g.whatToBring)]
            }
            switch g.name {
            case "Weekend Run Club":
                g.plan = "Monday: easy run. Wednesday: intervals. Friday: mobility. Weekend: group run or rest."
                g.guide = "Use a conversational pace for easy runs. Warm up before faster efforts; walk if needed. Leave a recovery day between hard sessions."
                g.soloActivities = [
                    SoloActivity(title: "Easy run", required: true, instructions: "20–30 min · Walk 5 min, jog at a conversational pace for 15–20 min, then walk 5 min."),
                    SoloActivity(title: "Run intervals", required: true, instructions: "6 × 1 min · After 5 min walking, alternate 1 min brisk running and 2 min walking. Cool down."),
                    SoloActivity(title: "Runner strength", required: true, instructions: "2 rounds · 10 chair squats, 8 reverse lunges per side, 12 calf raises; rest 60 sec."),
                    SoloActivity(title: "Mobility", required: false, instructions: "10 min · Gentle ankle circles, hip rotations and calf stretches; hold stretches 20 sec."),
                    SoloActivity(title: "Recovery walk", required: false, instructions: "20 min · Walk comfortably on a flat route."),
                ]
            case "Move Together":
                g.plan = "Monday: full-body circuit. Wednesday: cardio. Friday: core. Weekend: optional recovery."
                g.guide = "Choose a comfortable range of motion. Rest 45–60 seconds between exercises and stop if pain occurs."
                g.soloActivities = [
                    SoloActivity(title: "Full-body circuit", required: true, instructions: "3 rounds · 10 chair squats, 8 incline push-ups, 12 glute bridges and 10 bird dogs per side."),
                    SoloActivity(title: "Cardio challenge", required: true, instructions: "25 min · Alternate 3 min brisk walking with 2 min easy walking, five times."),
                    SoloActivity(title: "Core stability", required: true, instructions: "2 rounds · 8 dead bugs per side, 20 sec plank and 10 bird dogs per side."),
                    SoloActivity(title: "Balance practice", required: false, instructions: "8 min · Stand near support; balance 20 sec per leg, repeat three times."),
                    SoloActivity(title: "Recovery mobility", required: false, instructions: "12 min · Gentle shoulder rolls, hip circles and hamstring stretches."),
                ]
            case "Strength Club":
                g.plan = "Monday: lower body. Thursday: upper body. Add core on a separate day."
                g.guide = "Start with light resistance and leave 2–3 repetitions in reserve. Rest 60–90 seconds between sets."
                g.soloActivities = [
                    SoloActivity(title: "Lower body", required: true, instructions: "3 × 10 · Chair or goblet squats, glute bridges and supported reverse lunges; 10 reps each."),
                    SoloActivity(title: "Upper body", required: true, instructions: "3 × 10 · Incline push-ups, dumbbell rows and light shoulder presses; 10 reps each."),
                    SoloActivity(title: "Core control", required: true, instructions: "2 rounds · 8 dead bugs per side and 20 sec side plank per side."),
                    SoloActivity(title: "Hip hinge practice", required: false, instructions: "2 × 10 · Practice a slow hip hinge with a light weight or no weight; keep back neutral."),
                    SoloActivity(title: "Recovery", required: false, instructions: "15 min · Easy walking and gentle stretching."),
                ]
            case "Stronger Together":
                g.plan = "Tuesday: technique. Thursday: full body. Saturday: optional conditioning."
                g.guide = "Prioritize technique over load. Increase resistance only when all repetitions feel controlled."
                g.soloActivities = [
                    SoloActivity(title: "Technique session", required: true, instructions: "2 × 12 · Practice bodyweight squats, wall push-ups and hip hinges slowly."),
                    SoloActivity(title: "Full-body strength", required: true, instructions: "3 × 8 · Goblet squat, dumbbell row, incline push-up and glute bridge."),
                    SoloActivity(title: "Carry and core", required: true, instructions: "3 rounds · 30 sec light farmer carry and 8 dead bugs per side; rest 60 sec."),
                    SoloActivity(title: "Conditioning", required: false, instructions: "15 min · Alternate 2 min brisk walking with 1 min easy walking."),
                    SoloActivity(title: "Mobility", required: false, instructions: "10 min · Gentle hip, shoulder and ankle mobility."),
                ]
            case "The Mindful Collective":
                g.plan = "Monday: gentle flow. Wednesday: balance. Friday: restorative practice."
                g.guide = "Move slowly, breathe naturally and avoid forcing stretches. Use a chair or wall for support."
                g.soloActivities = [
                    SoloActivity(title: "Gentle yoga flow", required: true, instructions: "20 min · Repeat cat-cow, child’s pose, low lunge and mountain pose at a comfortable pace."),
                    SoloActivity(title: "Balance sequence", required: true, instructions: "10 min · Practice supported tree pose and heel-to-toe standing; 20 sec each side."),
                    SoloActivity(title: "Restorative mobility", required: true, instructions: "15 min · Gentle seated twists, supported forward fold and relaxed breathing."),
                    SoloActivity(title: "Breathing practice", required: false, instructions: "5 min · Sit comfortably and breathe slowly without holding your breath."),
                    SoloActivity(title: "Mindful walk", required: false, instructions: "15 min · Walk at an easy pace and notice your surroundings."),
                ]
            default: break
            }
            return g
        }
        requests = JoinRequest.samples(for: samples)
    }

    func status(of group: FitnessGroup) -> MembershipStatus {
        membership[group.id] ?? .notJoined
    }

    func group(withID id: UUID) -> FitnessGroup? {
        groups.first(where: { $0.id == id })
    }

    // MARK: - Member side

    /// Public group: join instantly. Private group: send a request for the coach to approve.
    /// A declined member can ask again.
    func join(_ group: FitnessGroup) throws {
        let current = status(of: group)
        guard current == .notJoined || current == .declined else { throw GroupError.alreadyJoined }
        if group.type == .publicGroup {
            membership[group.id] = .member
            update(group) { g in
                g.memberCount += 1
                Self.addToRoster(memberID: currentMemberID, name: currentMemberName, in: &g)
            }
        } else {
            membership[group.id] = .requested
            requests.append(JoinRequest(groupID: group.id,
                                        memberID: currentMemberID,
                                        memberName: currentMemberName))
        }
    }

    /// Leaving removes you from the roster and from every event you were going to.
    func leave(_ group: FitnessGroup) {
        guard status(of: group) == .member else { return }
        membership[group.id] = nil
        for event in group.events { EventReminder.cancel(eventID: event.id) }
        update(group) { g in
            g.memberCount = max(g.memberCount - 1, 0)
            g.roster.removeAll { $0.memberID == currentMemberID }
            for i in g.events.indices { g.events[i].goingIDs.remove(currentMemberID) }
        }
    }

    /// Only members can mark themselves as going. Marking going also sets a reminder one hour before.
    func toggleGoing(_ event: GroupEvent, in group: FitnessGroup) {
        guard status(of: group) == .member else { return }
        var nowGoing = false
        update(group) { g in
            guard let i = g.events.firstIndex(where: { $0.id == event.id }) else { return }
            if g.events[i].goingIDs.contains(currentMemberID) {
                g.events[i].goingIDs.remove(currentMemberID)
            } else {
                g.events[i].goingIDs.insert(currentMemberID)
                nowGoing = true
            }
        }
        if nowGoing {
            EventReminder.requestPermission()
            let reminderSet = EventReminder.schedule(eventID: event.id, title: event.title,
                                                     place: event.place, date: event.date)
            notices.add("You're going to \(event.title)",
                        reminderSet ? "A reminder is set for 1 hour before it starts."
                                    : "It starts in less than an hour, so no reminder was set.",
                        to: currentMemberName, groupID: group.id, eventID: event.id)
        } else {
            EventReminder.cancel(eventID: event.id)
        }
    }

    /// Browse list. Search looks at the name, description, interests and coach.
    /// Private groups you haven't joined are hidden from search results.
    func visibleGroups(search: String, interest: Interest?, joinedOnly: Bool = false) -> [FitnessGroup] {
        let query = search.trimmed
        return groups.filter { group in
            if joinedOnly && status(of: group) != .member { return false }
            if let interest, !group.interests.contains(interest) { return false }
            if query.isEmpty { return true }
            if group.type == .privateGroup && status(of: group) != .member { return false }
            return group.name.localizedCaseInsensitiveContains(query)
                || group.description.localizedCaseInsensitiveContains(query)
                || group.interestText.localizedCaseInsensitiveContains(query)
                || group.coachName.localizedCaseInsensitiveContains(query)
        }
    }

    // MARK: - Coach: join requests

    /// Pending requests for groups this coach leads.
    func requests(forCoach coachID: String) -> [JoinRequest] {
        requests.filter { request in
            group(withID: request.groupID)?.coachID == coachID
        }
    }

    /// Approve: the member joins, the count goes up and they appear in the roster.
    func approve(_ request: JoinRequest) {
        guard removeRequest(request), let group = group(withID: request.groupID) else { return }
        update(group) { g in
            g.memberCount += 1
            Self.addToRoster(memberID: request.memberID, name: request.memberName, in: &g)
        }
        notices.add("Request approved", "You can now join the events in \(group.name).", to: request.memberName, groupID: request.groupID)
        if request.memberID == currentMemberID { membership[request.groupID] = .member }
    }

    /// Decline: the request is removed and the member sees "Declined" (and can ask again).
    func decline(_ request: JoinRequest) {
        guard removeRequest(request) else { return }
        let groupName = group(withID: request.groupID)?.name ?? "the group"
        notices.add("Request declined", "Your request to join \(groupName) was declined. You can ask again.",
                    to: request.memberName, groupID: request.groupID)
        if request.memberID == currentMemberID { membership[request.groupID] = .declined }
    }

    // MARK: - Coach: manage groups

    func groups(ledBy coachID: String) -> [FitnessGroup] {
        groups.filter { $0.coachID == coachID }.sorted { $0.name < $1.name }
    }

    /// Create a public or private group. The name must be 3-40 characters and unique for this coach.
    func createGroup(name: String, description: String, interests: [Interest], type: GroupType,
                     activities: [EventActivity] = [], whatToBring: String = "",
                     meetingSchedule: String = "", meetingDate: Date? = nil, location: String = "", guide: String = "", plan: String = "", soloActivities: [SoloActivity] = []) throws {
        let title = name.trimmed
        guard (3...40).contains(title.count) else { throw GroupManageError.invalidName }
        guard !groups.contains(where: { $0.coachID == currentCoachID && $0.name.lowercased() == title.lowercased() })
        else { throw GroupManageError.duplicateName }
        guard !interests.isEmpty else { throw GroupManageError.noInterest }
        let about = description.trimmed
        groups.append(FitnessGroup(coachID: currentCoachID, coachName: currentCoachName,
                                   name: title,
                                   description: about.isEmpty ? "A new VYBE group." : about,
                                   interests: interests, type: type, memberCount: 0,
                                   activities: activities,
                                   whatToBring: whatToBring.trimmed,
                                   meetingSchedule: meetingSchedule.trimmed, meetingDate: meetingDate, location: location, guide: guide, plan: plan, soloActivities: soloActivities))
    }

    /// Members the coach can still invite, filtered by what they type (name, username or email).
    func invitable(for group: FitnessGroup, search: String) -> [DirectoryMember] {
        let query = search.trimmed.replacingOccurrences(of: "@", with: "").lowercased()
        let inGroup = Set((self.group(withID: group.id)?.roster ?? []).map(\.memberID))
        return directory.filter { person in
            guard !inGroup.contains(person.id), !invitations.contains(where: { $0.groupID == group.id && $0.person.id == person.id }) else { return false }
            if query.isEmpty { return true }
            return person.name.lowercased().contains(query)
                || person.username.lowercased().contains(query)
                || person.email.lowercased().contains(query)
        }
    }

    /// Invite by username or email. For now the member is added straight away
    /// (a real invite the member accepts comes with Feature 1 notifications).
    @discardableResult
    func invite(_ raw: String, to group: FitnessGroup) throws -> String {
        guard group.coachID == currentCoachID else { throw GroupManageError.notYourGroup }
        let handle = raw.trimmed.replacingOccurrences(of: "@", with: "").lowercased()
        guard !handle.isEmpty,
              let person = directory.first(where: { $0.username == handle || $0.email.lowercased() == handle })
        else { throw GroupManageError.noMemberFound }
        guard let current = self.group(withID: group.id),
              !current.roster.contains(where: { $0.memberID == person.id })
        else { throw GroupManageError.alreadyInGroup }

        guard !invitations.contains(where: { $0.groupID == group.id && $0.person.id == person.id }) else { throw GroupManageError.invalidEvent("Invitation already pending.") }
        invitations.append(Invitation(groupID: group.id, person: person))
        notices.add("Invitation to \(group.name)", "Coach \(currentCoachName) invited you.", to: person.name, groupID: group.id)
        return person.name
    }

    /// Remove a member (the screen asks for confirmation first).
    func removeMember(_ member: GroupMember, from group: FitnessGroup) {
        guard group.coachID == currentCoachID else { return }
        update(group) { g in
            g.roster.removeAll { $0.id == member.id }
            g.memberCount = max(g.memberCount - 1, 0)
            for i in g.events.indices { g.events[i].goingIDs.remove(member.memberID) }
        }
        if member.memberID == currentMemberID {
            membership[group.id] = nil
            for event in group.events { EventReminder.cancel(eventID: event.id) }
        }
    }

    /// The event title is 3-60 characters, the date cannot be in the past, and it must end after it starts.
    /// Every schedule item must fit inside the event. Members of the group are told about the new event.
    func addEvent(to group: FitnessGroup, title: String, place: String, date: Date, endDate: Date,
                  details: String = "", activities: [EventActivity] = [], whatToBring: String = "",
                  schedule: [EventSegment] = []) throws {
        guard group.coachID == currentCoachID else { throw GroupManageError.notYourGroup }
        let name = title.trimmed
        guard (3...60).contains(name.count) else {
            throw GroupManageError.invalidEvent("The event title must be 3 to 60 characters.")
        }
        guard date > .now else {
            throw GroupManageError.invalidEvent("The event date can't be in the past.")
        }
        guard endDate > date else {
            throw GroupManageError.invalidEvent("The end time must be after the start time.")
        }
        let about = details.trimmed
        guard about.count <= 300 else {
            throw GroupManageError.invalidEvent("The description can be up to 300 characters.")
        }
        for part in schedule {
            guard part.end > part.start, part.start >= date, part.end <= endDate else {
                throw GroupManageError.invalidEvent("Every schedule item must fit inside the event time.")
            }
        }
        let location = place.trimmed
        update(group) { g in
            g.events.append(GroupEvent(title: name,
                                       date: date,
                                       place: location.isEmpty ? "Location to be confirmed" : location,
                                       goingIDs: [],
                                       details: about,
                                       activities: activities,
                                       whatToBring: whatToBring.trimmed,
                                       endDate: endDate,
                                       schedule: schedule.sorted { $0.start < $1.start }))
            g.events.sort { $0.date < $1.date }
        }
        notices.add("New event in \(group.name)",
                    "\(name) · \(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))",
                    to: "Members of \(group.name)", groupID: group.id, eventID: self.group(withID: group.id)?.events.first(where: { $0.title == name && $0.date == date })?.id)
    }

    func editEvent(_ event: GroupEvent, in group: FitnessGroup, title: String, place: String, date: Date, endDate: Date, details: String, activities: [EventActivity], whatToBring: String, schedule: [EventSegment]) throws {
        guard let latest = self.group(withID: group.id), latest.coachID == currentCoachID else { throw GroupManageError.notYourGroup }
        guard let existing = latest.events.first(where: { $0.id == event.id }) else { throw GroupManageError.invalidEvent("This event no longer exists.") }
        let name = title.trimmed
        guard (3...60).contains(name.count) else { throw GroupManageError.invalidEvent("The event title must be 3 to 60 characters.") }
        guard date == existing.date || date > .now else { throw GroupManageError.invalidEvent("The new event date can't be in the past.") }
        guard endDate > date else { throw GroupManageError.invalidEvent("The end time must be after the start time.") }
        guard details.trimmed.count <= 300 else { throw GroupManageError.invalidEvent("The description can be up to 300 characters.") }
        guard schedule.allSatisfy({ $0.end > $0.start && $0.start >= date && $0.end <= endDate }) else { throw GroupManageError.invalidEvent("Every schedule item must fit inside the event time.") }
        var revised = existing
        revised.title = name
        revised.place = place.trimmed.isEmpty ? "Location to be confirmed" : place.trimmed
        revised.date = date
        revised.endDate = endDate
        revised.details = details.trimmed
        revised.activities = activities
        revised.whatToBring = whatToBring.trimmed
        revised.schedule = schedule.sorted { $0.start < $1.start }
        update(latest) { g in
            if let index = g.events.firstIndex(where: { $0.id == event.id }) {
                g.events[index] = revised
                g.events.sort { $0.date < $1.date }
            }
        }
        if revised.goingIDs.contains(currentMemberID) {
            EventReminder.cancel(eventID: revised.id)
            _ = EventReminder.schedule(eventID: revised.id, title: revised.title, place: revised.place, date: revised.date)
        }
        notices.add("Event updated in \(latest.name)", "\(name) · \(date.formatted(date: .abbreviated, time: .shortened))", to: "Members of \(latest.name)", groupID: latest.id, eventID: revised.id)
    }

    func deleteEvent(_ event: GroupEvent, in group: FitnessGroup) {
        guard group.coachID == currentCoachID else { return }
        EventReminder.cancel(eventID: event.id)
        update(group) { g in
            g.events.removeAll { $0.id == event.id }
        }
    }

    /// Delete a group (the screen asks for confirmation; members are notified once Feature 1 exists).
    func deleteGroup(_ group: FitnessGroup) {
        guard group.coachID == currentCoachID else { return }
        for event in group.events { EventReminder.cancel(eventID: event.id) }
        groups.removeAll { $0.id == group.id }
        membership[group.id] = nil
        requests.removeAll { $0.groupID == group.id }
    }

    // MARK: - Coach: analytics

    /// Calculated from the roster's workout numbers (later: Feature 3 workout data).
    func analytics(for group: FitnessGroup) -> GroupAnalytics {
        let people = group.roster
        let total = people.reduce(0) { $0 + $1.workoutsThisWeek }
        let active = people.filter { $0.workoutsThisWeek > 0 }.count
        var progress = 0.0
        for person in people {
            progress += min(Double(person.workoutsThisWeek) / Double(max(person.weeklyGoal, 1)), 1)
        }
        let completion = people.isEmpty ? 0 : progress / Double(people.count)
        return GroupAnalytics(totalWorkouts: total, activeMembers: active, rosterCount: people.count,
                              goalCompletion: completion, byDay: group.workoutsByDay)
    }

    // MARK: - Private helpers

    private static func addToRoster(memberID: String, name: String, in group: inout FitnessGroup,
                                    detail: String = "New member") {
        guard !group.roster.contains(where: { $0.memberID == memberID }) else { return }
        group.roster.append(GroupMember(memberID: memberID, name: name, detail: detail))
    }

    private func removeRequest(_ request: JoinRequest) -> Bool {
        guard let i = requests.firstIndex(where: { $0.id == request.id }) else { return false }
        requests.remove(at: i)
        return true
    }

    private func update(_ group: FitnessGroup, _ change: (inout FitnessGroup) -> Void) {
        guard let i = groups.firstIndex(where: { $0.id == group.id }) else { return }
        change(&groups[i])
    }
}
