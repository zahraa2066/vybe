import Foundation
import Observation

enum GroupError: LocalizedError {
    case alreadyJoined

    var errorDescription: String? {
        "You have already joined or requested this group."
    }
}

/// In-memory data and rules for Feature 7 (member side) and join approval (coach side).
/// Later, the same functions will read/write Firestore (groups, groups/{id}/members, events).
@Observable
final class GroupStore {
    // Provided by Feature 1 (login session) later.
    let currentMemberID = "member-alex"
    let currentMemberName = "Alex Morgan"
    let currentCoachID = "coach-me"

    var groups: [FitnessGroup]
    private(set) var membership: [UUID: MembershipStatus] = [:]
    private(set) var requests: [JoinRequest] = []

    init() {
        let samples = FitnessGroup.samples
        groups = samples
        requests = JoinRequest.samples(for: samples)
    }

    func status(of group: FitnessGroup) -> MembershipStatus {
        membership[group.id] ?? .notJoined
    }

    func group(withID id: UUID) -> FitnessGroup? {
        groups.first(where: { $0.id == id })
    }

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
        update(group) { g in
            g.memberCount = max(g.memberCount - 1, 0)
            g.roster.removeAll { $0.memberID == currentMemberID }
            for i in g.events.indices { g.events[i].goingIDs.remove(currentMemberID) }
        }
    }

    /// Only members of the group can mark themselves as going.
    func toggleGoing(_ event: GroupEvent, in group: FitnessGroup) {
        guard status(of: group) == .member else { return }
        update(group) { g in
            guard let i = g.events.firstIndex(where: { $0.id == event.id }) else { return }
            if g.events[i].goingIDs.contains(currentMemberID) {
                g.events[i].goingIDs.remove(currentMemberID)
            } else {
                g.events[i].goingIDs.insert(currentMemberID)
            }
        }
    }

    /// Browse list. Private groups you haven't joined are hidden from search results.
    func visibleGroups(search: String, interest: Interest?) -> [FitnessGroup] {
        let query = search.trimmed
        return groups.filter { group in
            if let interest, !group.interests.contains(interest) { return false }
            if query.isEmpty { return true }
            if group.type == .privateGroup && status(of: group) != .member { return false }
            return group.name.localizedCaseInsensitiveContains(query)
                || group.description.localizedCaseInsensitiveContains(query)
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
        if request.memberID == currentMemberID { membership[request.groupID] = .member }
    }

    /// Decline: the request is removed and the member sees "Declined" (and can ask again).
    func decline(_ request: JoinRequest) {
        guard removeRequest(request) else { return }
        if request.memberID == currentMemberID { membership[request.groupID] = .declined }
    }

    // MARK: - Private helpers

    private static func addToRoster(memberID: String, name: String, in group: inout FitnessGroup) {
        guard !group.roster.contains(where: { $0.memberID == memberID }) else { return }
        group.roster.append(GroupMember(memberID: memberID, name: name, detail: "New member"))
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
