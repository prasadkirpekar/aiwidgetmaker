import Foundation
import EventKit

// Read-only EventKit helper returning manifest-aligned v2 field maps for
// `calendar` and `reminders` sources.
public struct EventKitSnapshotReader: Sendable {
    public init() {}

    public static var isAuthorized: Bool {
        EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }
    public static var isDenied: Bool {
        let s = EKEventStore.authorizationStatus(for: .event)
        return s == .denied || s == .restricted
    }

    public static var calendarStatus: String {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: return "granted"
        case .denied, .restricted: return "denied"
        case .notDetermined, .writeOnly: return "notDetermined"
        @unknown default: return "notDetermined"
        }
    }

    public static var remindersStatus: String {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess: return "granted"
        case .denied, .restricted: return "denied"
        case .notDetermined, .writeOnly: return "notDetermined"
        @unknown default: return "notDetermined"
        }
    }

    public func readCalendarFields(requestIfNeeded: Bool) async -> [String: StateValue]? {
        let store = EKEventStore()
        var granted = Self.isAuthorized
        if !granted && requestIfNeeded {
            granted = (try? await store.requestFullAccessToEvents()) ?? false
        }
        guard granted else { return nil }

        let start = Date()
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        let events = store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
            .filter { !$0.isAllDay && $0.endDate > start }
            .sorted { $0.startDate < $1.startDate }

        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        let iso = ISO8601DateFormatter()

        var out: [String: StateValue] = [
            "eventCount": .number(Double(events.count))
        ]
        let titles = Array(events.prefix(6).map { ev in
            "\(formatter.string(from: ev.startDate)) · \(ev.title ?? "Event")"
        })
        if !titles.isEmpty {
            out["eventTitles"] = .list(titles)
            out["bullets"] = .list(titles)
        } else {
            out["eventTitles"] = .list(["No remaining events today"])
            out["bullets"] = .list(["No remaining events today"])
        }

        if let next = events.first {
            let minutes = max(0, Int(next.startDate.timeIntervalSinceNow / 60))
            let inStr = minutes < 60 ? "In \(minutes)m" : "In \(minutes / 60)h"
            out["inMinutes"] = .text(inStr)
            out["meetingTitle"] = .text(next.title ?? "Meeting")
            out["headline"] = .text(next.title ?? "Meeting")
            out["kicker"] = .text(inStr)
            out["meetingTime"] = .text(formatter.string(from: next.startDate))
            if let loc = next.location, !loc.isEmpty {
                out["meetingLocation"] = .text(loc)
            }
            out["meetingTimestamp"] = .text(iso.string(from: next.startDate))
        } else {
            out["inMinutes"] = .text("Clear")
            out["meetingTitle"] = .text("No upcoming events")
            out["headline"] = .text("Schedule clear")
            out["kicker"] = .text("Today")
            out["meetingTimestamp"] = .null
        }
        return out
    }

    public func readReminderFields(requestIfNeeded: Bool) async -> [String: StateValue]? {
        let store = EKEventStore()
        var granted = EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
        if !granted && requestIfNeeded {
            granted = (try? await store.requestFullAccessToReminders()) ?? false
        }
        guard granted else { return nil }

        let pred = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        let reminders: [EKReminder] = await withCheckedContinuation { cont in
            store.fetchReminders(matching: pred) { items in
                cont.resume(returning: items ?? [])
            }
        }
        let rTitles = Array(reminders.prefix(6).compactMap { $0.title?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
        var out: [String: StateValue] = [
            "reminderCount": .number(Double(reminders.count)),
            "reminderTitles": .list(rTitles),
            "reminders": .checklist(rTitles.map { ChecklistEntry(label: $0, done: false) }),
        ]
        if rTitles.isEmpty {
            out["reminders"] = .checklist([ChecklistEntry(label: "All clear", done: true)])
        }
        return out
    }
}
