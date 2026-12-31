//
//  NoticeCenter.swift
//  vybe
//
//  In-app notices and phone reminders for Features 7 and 8.
//  This is a STAND-IN for Feature 1's shared createNotification function. When Feature 1 is merged,
//  replace the calls to `notices.add(...)` with createNotification(...) and filter by recipient.
//

import Foundation
import Observation
import UserNotifications

/// One in-app notification.
struct Notice: Identifiable {
    var id = UUID()
    var title: String
    var body: String
    /// Who the notice is for (shown so both sides can be tested in one app).
    var recipient: String
    var createdAt: Date = .now
    var isRead = false
    var groupID: UUID? = nil
    var eventID: UUID? = nil
    var feedbackRequestID: UUID? = nil
    var feedbackMemberID: String? = nil
}

@Observable
final class NoticeCenter {
    private(set) var notices: [Notice] = []

    var unreadCount: Int { notices.filter { !$0.isRead }.count }

    func add(_ title: String, _ body: String, to recipient: String, groupID: UUID? = nil, eventID: UUID? = nil, feedbackRequestID: UUID? = nil, feedbackMemberID: String? = nil) {
        notices.insert(Notice(title: title, body: body, recipient: recipient, groupID: groupID, eventID: eventID, feedbackRequestID: feedbackRequestID, feedbackMemberID: feedbackMemberID), at: 0)
    }

    func deleteAll() { notices.removeAll() }

    func markAllRead() {
        for i in notices.indices { notices[i].isRead = true }
    }

    func delete(_ id: UUID) {
        notices.removeAll { $0.id == id }
    }
}

/// A phone notification one hour before an event the member marked as "Going".
enum EventReminder {
    private static func identifier(for eventID: UUID) -> String { "event-\(eventID.uuidString)" }

    /// Asks once for permission to show notifications.
    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Returns false when the event starts in under an hour, so no reminder can be set.
    @discardableResult
    static func schedule(eventID: UUID, title: String, place: String, date: Date) -> Bool {
        let fireDate = date.addingTimeInterval(-3600)
        guard fireDate > .now else { return false }

        let content = UNMutableNotificationContent()
        content.title = "Starting soon: \(title)"
        content.body = "\(date.formatted(date: .omitted, time: .shortened)) · \(place)"
        content.sound = .default

        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: identifier(for: eventID), content: content, trigger: trigger))
        return true
    }

    static func cancel(eventID: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier(for: eventID)])
    }
}
