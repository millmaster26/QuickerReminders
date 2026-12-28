import Foundation

/// Made-up reminders for trying the app. Nothing here touches Reminders.
@MainActor public final class SampleStore: ReminderStore {
    public static let inboxID = "inbox"
    static let removedID = "removed"

    private struct Entry { var item: ReminderItem; var listID: String }
    private var entries: [Entry]
    private var before: [Entry]?
    private let calendar: Calendar

    public init(now: Date = Date(), calendar: Calendar = .current) {
        self.calendar = calendar
        func item(_ n: Int, _ title: String, _ notes: String = "", due: Date? = nil) -> Entry {
            Entry(item: ReminderItem(id: "sample-\(n)", title: title, notes: notes, due: due), listID: SampleStore.inboxID)
        }
        entries = [
            item(1, "Return library books by Friday"),
            item(2, "Buy oat milk and coffee filters"),
            item(3, "Finish lab report", "Needs the error analysis and two plots"),
            item(4, "asdf"),
            item(5, "Book dentist appointment"),
            item(6, "Practice presentation out loud tomorrow"),
            item(7, "Fix the squeaky door"),
            item(8, "Reply to Sam about the camping trip"),
            item(9, "Pay electricity bill", due: Dates.day(2, from: now, calendar: calendar)),
            item(10, "test 123"),
            item(11, "Read chapter 6"),
            item(12, "Birthday gift for Maya", "She likes puzzles"),
        ]
    }

    public func connect() async throws {}

    public func lists() -> [ReminderList] {
        [("inbox", "Inbox"), ("home", "Home"), ("school", "School"), ("errands", "Errands"), ("people", "Friends and Family")]
            .map { ReminderList(id: $0.0, title: $0.1, account: "Samples") }
    }

    public func items(in listID: String) async throws -> [ReminderItem] {
        entries.filter { $0.listID == listID }.map(\.item)
    }

    public func apply(_ rows: [Row], inbox: String, options: ApplyOptions) async throws -> ApplyResult {
        before = entries
        var result = ApplyResult()
        for row in rows {
            guard let i = entries.firstIndex(where: { $0.item.id == row.id }) else {
                result.problems.append("\"\(row.item.title)\" is no longer there.")
                continue
            }
            if row.decision.keep {
                entries[i].item.effort = row.decision.effort
                entries[i].item.due = row.decision.due
                if let list = row.decision.listID { entries[i].listID = list }
                result.kept += 1
            } else {
                entries[i].listID = Self.removedID
                result.removed += 1
            }
            result.done.insert(row.id)
        }
        return result
    }

    public var canUndo: Bool { before != nil }

    public func undo() async throws -> Int {
        guard let old = before else { return 0 }
        let changed = zip(entries, old).filter { $0.listID != $1.listID || $0.item != $1.item }.count
        entries = old
        before = nil
        return changed
    }
}
