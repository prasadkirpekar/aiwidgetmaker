import Foundation
import EventKit

// Read-only EventKit helper (LLD §3). Returns nil without permission instead of
// crashing; the Meeting Prep widget falls back to its cached snapshot.
public struct EventKitSnapshotReader: Sendable {
    public init() {}

    /// Reading status requires NO prompt. `.fullAccess` is the iOS 17 status.
    public static var isAuthorized: Bool {
        EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }
    public static var isDenied: Bool {
        let s = EKEventStore.authorizationStatus(for: .event)
        return s == .denied || s == .restricted
    }

    public func nextMeetingSnapshot() async -> WidgetSnapshot? {
        var snap = WidgetSnapshot(widgetId: "calendar")
        let updated = await refresh(into: &snap, requestIfNeeded: true)
        return updated ? snap : nil
    }

    @discardableResult
    public func refresh(into snapshot: inout WidgetSnapshot, requestIfNeeded: Bool) async -> Bool {
        let store = EKEventStore()
        var eventGranted = Self.isAuthorized
        if !eventGranted && requestIfNeeded {
            eventGranted = (try? await store.requestFullAccessToEvents()) ?? false
        }
        var didUpdate = false
        if eventGranted {
            let start = Date()
            let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
            let events = store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
                .filter { !$0.isAllDay && $0.endDate > start }
                .sorted { $0.startDate < $1.startDate }
            snapshot.numbers["eventCount"] = Double(events.count)
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            formatter.dateStyle = .none
            let titles = Array(events.prefix(6).map { ev in
                "\(formatter.string(from: ev.startDate)) · \(ev.title ?? "Event")"
            })
            if !titles.isEmpty {
                snapshot.stringArrays["eventTitles"] = titles
                snapshot.stringArrays["bullets"] = titles
            } else {
                snapshot.stringArrays["eventTitles"] = ["No remaining events today"]
            }
            if let next = events.first {
                let minutes = max(0, Int(next.startDate.timeIntervalSinceNow / 60))
                snapshot.strings["inMinutes"] = minutes < 60 ? "In \(minutes)m" : "In \(minutes / 60)h"
                snapshot.strings["meetingTitle"] = next.title ?? "Meeting"
                snapshot.strings["headline"] = next.title ?? "Meeting"
                snapshot.strings["kicker"] = snapshot.strings["inMinutes"] ?? "Next Event"
                snapshot.strings["meetingTime"] = formatter.string(from: next.startDate)
                if let loc = next.location, !loc.isEmpty {
                    snapshot.strings["meetingLocation"] = loc
                }
                snapshot.timestamps["meetingTimestamp"] = next.startDate
            } else {
                snapshot.strings["inMinutes"] = "Clear"
                snapshot.strings["meetingTitle"] = "No upcoming events"
                snapshot.strings["headline"] = "Schedule clear"
                snapshot.strings["kicker"] = "Today"
            }
            didUpdate = true
        }

        if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess {
            let pred = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
            let reminders: [EKReminder] = await withCheckedContinuation { cont in
                store.fetchReminders(matching: pred) { items in
                    cont.resume(returning: items ?? [])
                }
            }
            snapshot.numbers["reminderCount"] = Double(reminders.count)
            let rTitles = Array(reminders.prefix(6).compactMap { $0.title?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
            if !rTitles.isEmpty {
                snapshot.stringArrays["reminderTitles"] = rTitles
                snapshot.checklists["reminders"] = rTitles.map { ChecklistEntry(label: $0, done: false) }
            }
            didUpdate = true
        }

        return didUpdate
    }
}
