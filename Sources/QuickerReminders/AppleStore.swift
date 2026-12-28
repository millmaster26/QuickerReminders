import EventKit
import TriageCore

/// The person's own reminders.
@MainActor final class AppleStore: ReminderStore {
    /// Removed reminders go here instead of being deleted.
    static let removedTitle = "Removed by Quicker Reminders"
    private static let undoFile = AppFiles.folder.appendingPathComponent("undo.json")

    /// A reminder as it was before Apply.
    private struct Saved: Codable {
        var id: String
        var listID: String
        var priority: Int
        var due: DateComponents?
        var start: DateComponents?
        var alarms: [Date]
    }

    private let store = EKEventStore()
    private var saved: [Saved]

    init() {
        saved = (try? JSONDecoder().decode([Saved].self, from: Data(contentsOf: AppleStore.undoFile))) ?? []
    }

    func connect() async throws {
        guard try await store.requestFullAccessToReminders() else {
            throw StoreError("Quicker Reminders needs access to your reminders. Turn it on in System Settings, Privacy & Security, Reminders.")
        }
    }

    // MARK: Reading

    private var editable: [EKCalendar] {
        store.calendars(for: .reminder).filter { $0.allowsContentModifications }
    }

    private func calendar(_ id: String) -> EKCalendar? {
        editable.first { $0.calendarIdentifier == id }
    }

    func lists() -> [ReminderList] {
        editable.filter { $0.title != AppleStore.removedTitle }
            .map { ReminderList(id: $0.calendarIdentifier, title: $0.title, account: $0.source?.title ?? "") }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    private struct Found: @unchecked Sendable { var reminders: [EKReminder] }

    func items(in listID: String) async throws -> [ReminderItem] {
        guard let list = calendar(listID) else { throw StoreError("That list is no longer in Reminders.") }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: [list])
        let found: Found = await withCheckedContinuation { done in
            store.fetchReminders(matching: predicate) { done.resume(returning: Found(reminders: $0 ?? [])) }
        }
        let newest = found.reminders.sorted { ($0.creationDate ?? .distantPast) > ($1.creationDate ?? .distantPast) }
        return newest.map { r in
            let parts = r.dueDateComponents
            return ReminderItem(id: r.calendarItemIdentifier, title: r.title ?? "", notes: r.notes ?? "",
                                effort: Effort(priority: r.priority),
                                due: parts.flatMap { Calendar.current.date(from: $0) },
                                dueHasTime: parts?.hour != nil,
                                repeats: r.hasRecurrenceRules)
        }
    }

    // MARK: Changing

    func apply(_ rows: [Row], inbox: String, options: ApplyOptions) async throws -> ApplyResult {
        guard let inboxList = calendar(inbox) else {
            throw StoreError("Your inbox list is no longer in Reminders. Nothing was changed.")
        }
        var result = ApplyResult()
        var ready: [(row: Row, reminder: EKReminder)] = []
        for row in rows {
            guard let r = store.calendarItem(withIdentifier: row.id) as? EKReminder, !r.isCompleted,
                  r.calendar?.calendarIdentifier == inbox else {
                result.problems.append("\"\(row.item.title)\" is no longer in your inbox.")
                continue
            }
            ready.append((row: row, reminder: r))
        }

        // Flags go first, while everything is still in the inbox. If this fails, nothing has been moved yet.
        if options.flagKept {
            let kept = ready.filter { $0.row.decision.keep }.map { $0.row.id }
            try await Flags.set(kept, inList: inboxList.title)
        }

        var removed: EKCalendar?
        if ready.contains(where: { !$0.row.decision.keep }) { removed = try listForRemoved(like: inboxList) }

        var before: [Saved] = []
        for (row, r) in ready {
            var old = snapshot(r)
            do {
                if row.decision.keep {
                    if row.decision.effort != row.item.effort { r.priority = row.decision.effort.priority }
                    if row.dueChanged() { setDue(row.decision.due, on: r, item: row.item) }
                    if let id = row.decision.listID {
                        guard let list = calendar(id) else { throw StoreError("its new list no longer exists") }
                        r.calendar = list
                    }
                } else if let removed {
                    r.calendar = removed
                }
                try store.save(r, commit: true)
                old.id = r.calendarItemIdentifier
                before.append(old)
                result.done.insert(row.id)
                if row.decision.keep { result.kept += 1 } else { result.removed += 1 }
            } catch {
                r.rollback()
                result.problems.append("\"\(row.item.title)\" was not changed: \(error.localizedDescription)")
            }
        }
        if !before.isEmpty { remember(before) }
        return result
    }

    private func snapshot(_ r: EKReminder) -> Saved {
        Saved(id: r.calendarItemIdentifier, listID: r.calendar?.calendarIdentifier ?? "", priority: r.priority,
              due: r.dueDateComponents, start: r.startDateComponents,
              alarms: (r.alarms ?? []).compactMap { $0.absoluteDate })
    }

    private func removeFixedAlarms(_ r: EKReminder) {
        for alarm in r.alarms ?? [] where alarm.absoluteDate != nil { r.removeAlarm(alarm) }
    }

    /// Changes the day. A time of day is kept, and an alert at a fixed time moves with it.
    private func setDue(_ day: Date?, on r: EKReminder, item: ReminderItem) {
        let calendar = Calendar.current
        removeFixedAlarms(r)
        guard let day else {
            r.startDateComponents = nil
            r.dueDateComponents = nil
            return
        }
        var parts: DateComponents
        if item.dueHasTime, let old = item.due {
            let moment = Dates.combine(day: day, time: old, calendar: calendar)
            parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: moment)
            r.addAlarm(EKAlarm(absoluteDate: moment))
        } else {
            parts = calendar.dateComponents([.year, .month, .day], from: day)
        }
        parts.calendar = calendar
        if r.startDateComponents != nil { r.startDateComponents = parts }
        r.dueDateComponents = parts
    }

    /// The list for removed reminders, in the same account as the inbox. It is made the first time it is needed.
    private func listForRemoved(like inbox: EKCalendar) throws -> EKCalendar {
        let account = inbox.source?.sourceIdentifier
        if let list = editable.first(where: { $0.title == AppleStore.removedTitle && $0.source?.sourceIdentifier == account }) {
            return list
        }
        let list = EKCalendar(for: .reminder, eventStore: store)
        list.title = AppleStore.removedTitle
        list.source = inbox.source
        try store.saveCalendar(list, commit: true)
        return list
    }

    // MARK: Undo

    var canUndo: Bool { !saved.isEmpty }

    private func remember(_ batch: [Saved]) {
        saved = batch
        try? FileManager.default.createDirectory(at: AppFiles.folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(batch).write(to: AppleStore.undoFile, options: .atomic)
    }

    func undo() async throws -> Int {
        var left: [Saved] = []
        var restored = 0
        for old in saved {
            guard let r = store.calendarItem(withIdentifier: old.id) as? EKReminder, let list = calendar(old.listID) else { continue }
            do {
                r.calendar = list
                r.priority = old.priority
                removeFixedAlarms(r)
                r.startDateComponents = old.start
                r.dueDateComponents = old.due
                for date in old.alarms { r.addAlarm(EKAlarm(absoluteDate: date)) }
                try store.save(r, commit: true)
                restored += 1
            } catch {
                r.rollback()
                left.append(old)
            }
        }
        remember(left)
        if !left.isEmpty { throw StoreError("Some reminders could not be put back (\(left.count)). Choose Undo to try them again.") }
        return restored
    }
}
