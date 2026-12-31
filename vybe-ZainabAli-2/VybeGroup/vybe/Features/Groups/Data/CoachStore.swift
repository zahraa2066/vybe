import Foundation
import Observation

/// In-memory data and rules for Feature 8 (coach side). Later this uses Firestore.
@Observable
final class CoachStore {
    var members: [CoachMember] = CoachMember.samples

    /// Plans a coach can assign (later loaded from Firestore).
    static let availablePlans = ["Full Body Basics", "Strength Builder", "Cardio Starter", "Mobility & Recovery"]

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

    /// Assign, change or remove (nil) a member's training plan.
    func assignPlan(_ plan: String?, to memberID: String) {
        guard let i = members.firstIndex(where: { $0.id == memberID }) else { return }
        members[i].planName = plan
    }
}
