import Foundation
import Observation

enum FeedbackError: LocalizedError {
    case empty, tooLong, replyTooLong, requestUnavailable

    var errorDescription: String? {
        switch self {
        case .requestUnavailable: return "This request is no longer available."
        case .empty: return "Write a message first."
        case .tooLong: return "Feedback can be up to 500 characters."
        case .replyTooLong: return "Replies can be up to 200 characters."
        }
    }
}

enum PlanError: LocalizedError {
    case noneSelected
    case alreadyAssigned(String)
    case noteTooLong
    case emptyWorkouts(String)

    var errorDescription: String? {
        switch self {
        case .emptyWorkouts(let name): return "Choose at least one workout for \(name)."
        case .noneSelected: return "Choose at least one plan."
        case .alreadyAssigned(let names): return "Already assigned to this member: \(names)."
        case .noteTooLong: return "The note can be up to 200 characters."
        }
    }
}

/// A plan together with the assignment that links it to a member.
struct AssignedPlan: Identifiable {
    let assignment: PlanAssignment
    let plan: TrainingPlan
    var id: UUID { assignment.id }
}

/// In-memory data and rules for Feature 8 (coach side). Later this uses Firestore.
@Observable
final class CoachStore {
    var members: [CoachMember] = CoachMember.samples
    /// In-app notices. Stand-in for Feature 1's createNotification (shared with GroupStore).
    let notices: NoticeCenter
    private(set) var plans: [TrainingPlan] = TrainingPlan.samples
    private(set) var assignments: [PlanAssignment]
    private(set) var feedback: [Feedback] = Feedback.samples

    init(notices: NoticeCenter = NoticeCenter()) {
        self.notices = notices
        assignments = [
            PlanAssignment(planID: "full-body", memberID: "alex", note: ""),
            PlanAssignment(planID: "strength-builder", memberID: "sarah", note: "Keep the weights light this week."),
            PlanAssignment(planID: "full-body", memberID: "mia", note: ""),
            PlanAssignment(planID: "strength-builder", memberID: "sam", note: ""),
            PlanAssignment(planID: "mobility", memberID: "sam", note: "Use this on rest days.")
        ]
    }

    /// Search by name or email, plus the All / Active / Needs support filter.
    /// Members who need support are listed first, then everyone by name.
    func filteredMembers(search: String, filter: MemberFilter) -> [CoachMember] {
        let query = search.trimmed
        let matches = members.filter { member in
            switch filter {
            case .all: break
            case .active: if !member.isActive { return false }
            case .needsSupport: if !member.needsSupport { return false }
            }
            if query.isEmpty { return true }
            return member.name.localizedCaseInsensitiveContains(query)
                || member.email.localizedCaseInsensitiveContains(query)
        }
        return matches.sorted { a, b in
            if a.needsSupport != b.needsSupport { return a.needsSupport }
            return a.name < b.name
        }
    }

    // MARK: - Training plans

    func plan(withID id: String) -> TrainingPlan? { plans.first { $0.id == id } }

    func isAssigned(planID: String, to memberID: String) -> Bool {
        assignments.contains { $0.planID == planID && $0.memberID == memberID }
    }

    /// A member can have several plans at the same time.
    func assignedPlans(for memberID: String) -> [AssignedPlan] {
        assignments
            .filter { $0.memberID == memberID }
            .compactMap { assignment in
                guard var found = plan(withID: assignment.planID) else { return nil }
                if let custom = assignment.customWorkouts { found.workouts = custom }
                return AssignedPlan(assignment: assignment, plan: found)
            }
            .sorted { $0.assignment.assignedAt < $1.assignment.assignedAt }
    }

    /// Give one or more plans to a member with an optional note. The member is notified.
    /// Assigning a plan the member already has shows a warning (nothing is assigned).
    func assign(planIDs: Set<String>, to memberID: String, note: String, customWorkouts: [String: [String]] = [:]) throws {
        guard !planIDs.isEmpty else { throw PlanError.noneSelected }
        let text = note.trimmed
        guard text.count <= 200 else { throw PlanError.noteTooLong }

        let chosen = plans.filter { planIDs.contains($0.id) }
        guard !chosen.isEmpty else { throw PlanError.noneSelected }
        for plan in chosen {
            let existing = assignments.first { $0.planID == plan.id && $0.memberID == memberID }
            guard !(customWorkouts[plan.id] ?? existing?.customWorkouts ?? plan.workouts).isEmpty else { throw PlanError.emptyWorkouts(plan.name) }
        }
        let memberName = members.first(where: { $0.id == memberID })?.name ?? "Member"
        for plan in chosen {
            if let i = assignments.firstIndex(where: { $0.planID == plan.id && $0.memberID == memberID }) {
                if let workouts = customWorkouts[plan.id] { assignments[i].customWorkouts = workouts }
                if !text.isEmpty { assignments[i].note = text }
                notices.add("Updated training plan: \(plan.name)", "Your coach updated your plan.", to: memberName)
            } else {
                assignments.append(PlanAssignment(planID: plan.id, memberID: memberID, note: text, customWorkouts: customWorkouts[plan.id]))
                notices.add("New training plan: \(plan.name)", text.isEmpty ? "Your coach assigned you a new plan." : "Coach note: \(text)", to: memberName)
            }
        }
    }

    var workoutLibrary: [String] {
        Array(Set(plans.flatMap { $0.workouts } + assignments.flatMap { $0.customWorkouts ?? [] })).sorted()
    }

    /// Take one plan away from a member (the screen asks for confirmation first).
    func unassign(_ assignmentID: UUID) {
        assignments.removeAll { $0.id == assignmentID }
    }

    struct FeedbackRequest: Identifiable {
        var id = UUID()
        var memberID: String
        var coachID: String
        var topics: [String]
        var createdAt: Date = .now
        var completedAt: Date? = nil
    }
    private(set) var feedbackRequests: [FeedbackRequest] = []
    func requestFeedback(memberID: String, coachID: String, topics: [String]) {
        guard !topics.isEmpty else { return }
        let request = FeedbackRequest(memberID: memberID, coachID: coachID, topics: topics)
        feedbackRequests.append(request)
        notices.add("Feedback requested", topics.joined(separator: ", "), to: coachID, feedbackRequestID: request.id)
    }
    func respondToRequest(_ id: UUID, coachID: String, text: String) throws {
        guard let index = feedbackRequests.firstIndex(where: {
            $0.id == id && $0.coachID == coachID && $0.completedAt == nil
        }) else { throw FeedbackError.requestUnavailable }
        let memberID = feedbackRequests[index].memberID
        try sendFeedback(text, to: memberID)
        feedbackRequests[index].completedAt = .now
    }
    // MARK: - Feedback

    /// Feedback sent to one member, newest first.
    func feedback(for memberID: String) -> [Feedback] {
        feedback.filter { $0.memberID == memberID }.sorted { $0.createdAt > $1.createdAt }
    }

    /// Feedback must be 1-500 characters. The member is notified.
    func sendFeedback(_ text: String, to memberID: String) throws {
        let body = text.trimmed
        guard !body.isEmpty else { throw FeedbackError.empty }
        guard body.count <= 500 else { throw FeedbackError.tooLong }
        feedback.append(Feedback(memberID: memberID, text: body))
        let memberName = members.first(where: { $0.id == memberID })?.name ?? "Member"
        notices.add("New feedback from your coach", String(body.prefix(80)), to: memberName, feedbackMemberID: memberID)
    }

    func deleteFeedback(_ id: UUID) {
        feedback.removeAll { $0.id == id }
    }

    /// A short reply (1-200 characters) on a feedback message, from the member or the coach.
    func reply(to feedbackID: UUID, text: String, fromCoach: Bool) throws {
        let body = text.trimmed
        guard !body.isEmpty else { throw FeedbackError.empty }
        guard body.count <= 200 else { throw FeedbackError.replyTooLong }
        guard let i = feedback.firstIndex(where: { $0.id == feedbackID }) else { return }
        feedback[i].replies.append(FeedbackReply(fromCoach: fromCoach, text: body))
    }
}
