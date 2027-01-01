//
//  JoinRequest.swift
//  vybe
//
//  Created by fatema on 12/12/2026.
//

import Foundation

/// A member's request to join a private group. Later: groups/{id}/requests in Firestore.
struct JoinRequest: Identifiable {
    var id = UUID()
    let groupID: UUID
    let memberID: String
    var memberName: String
    var requestedAt: Date = .now
}

// MARK: - Sample data (replaced by Firestore later)

extension JoinRequest {
    static func samples(for groups: [FitnessGroup]) -> [JoinRequest] {
        var result: [JoinRequest] = []
        if let strength = groups.first(where: { $0.name == "Strength Club" }) {
            result.append(JoinRequest(groupID: strength.id, memberID: "member-noor", memberName: "Noor Hassan"))
            result.append(JoinRequest(groupID: strength.id, memberID: "member-layla", memberName: "Layla Ahmed"))
        }
        // Belongs to a different coach, so Maya never sees it.
        if let other = groups.first(where: { $0.name == "Stronger Together" }) {
            result.append(JoinRequest(groupID: other.id, memberID: "member-omar", memberName: "Omar Khalid"))
        }
        return result
    }
}
