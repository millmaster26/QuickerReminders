import XCTest
@testable import TriageCore

final class TriageCoreTests: XCTestCase {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        c.locale = Locale(identifier: "en_US")
        return c
    }()

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func testEffortMatchesRemindersPriority() {
        for e in Effort.allCases { XCTAssertEqual(Effort(priority: e.priority), e) }
        XCTAssertEqual(Effort.high.marks, "!!!")
    }

    func testUntouchedRowChangesNothing() {
        let item = ReminderItem(id: "1", title: "A", effort: .medium, due: date(2027, 1, 4, 9), dueHasTime: true)
        XCTAssertFalse(Row(item).changes(calendar: calendar))
    }

    func testSuggestionNeverOverwritesAChoice() {
        var row = Row(ReminderItem(id: "1", title: "A"))
        row.setEffort(.high)
        row.setKeep(true)
        row.suggest(Decision(keep: false, effort: .low, listID: "home"), reason: "")
        XCTAssertTrue(row.decision.keep)
        XCTAssertEqual(row.decision.effort, .high)
        XCTAssertEqual(row.decision.listID, "home")
    }

    func testRepeatingReminderKeepsItsDate() {
        let due = date(2027, 1, 4)
        var row = Row(ReminderItem(id: "1", title: "A", due: due, repeats: true))
        row.setDue(nil)
        XCTAssertEqual(row.decision.due, due)
        row.suggest(Decision(due: nil), reason: "")
        XCTAssertEqual(row.decision.due, due)
    }

    func testChangingTheDayKeepsTheTime() {
        XCTAssertEqual(Dates.combine(day: date(2027, 1, 8), time: date(2027, 1, 4, 14, 30), calendar: calendar), date(2027, 1, 8, 14, 30))
    }

    func testNextMondayIsNeverToday() {
        XCTAssertEqual(Dates.nextMonday(after: date(2026, 12, 27, 20), calendar: calendar), date(2026, 12, 28))
        XCTAssertEqual(Dates.nextMonday(after: date(2026, 12, 28, 9), calendar: calendar), date(2027, 1, 4))
    }

    func testListLabelsAreUnique() {
        let lists = [ReminderList(id: "a", title: "Home", account: "iCloud"), ReminderList(id: "b", title: "Home", account: "Work"),
                     ReminderList(id: "c", title: "Home", account: "Work"), ReminderList(id: "d", title: SortingPrompt.stay)]
        let labels = SortingPrompt.labels(for: lists).map(\.label)
        XCTAssertEqual(Set(labels + [SortingPrompt.stay]).count, 5)
        XCTAssertEqual(labels[1], "Home (Work)")
    }

    func testCorrectionsRecordOnlyOverrides() {
        let lists = [ReminderList(id: "home", title: "Home")]
        var row = Row(ReminderItem(id: "1", title: "A"))
        XCTAssertTrue(Correction.find(in: [row], lists: lists, now: Date()).isEmpty)
        row.suggest(Decision(effort: .low), reason: "")
        XCTAssertTrue(Correction.find(in: [row], lists: lists, now: Date()).isEmpty)
        row.setEffort(.high)
        row.setList("home")
        let found = Correction.find(in: [row], lists: lists, now: Date())
        XCTAssertEqual(found.map(\.field), [.effort, .list])
        XCTAssertEqual(found[1].chosen, "Home")
    }

    func testCorrectionStoreSavesAndClears() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("qr-\(UUID().uuidString)/corrections.json")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        var store = CorrectionStore(file: file)
        let one = Correction(date: date(2027, 1, 1), title: "A", field: .effort, suggested: "1", chosen: "3")
        try store.add(Array(repeating: one, count: CorrectionStore.limit + 5))
        XCTAssertEqual(CorrectionStore(file: file).all.count, CorrectionStore.limit)
        try store.clear()
        XCTAssertTrue(CorrectionStore(file: file).all.isEmpty)
    }

    @MainActor func testSampleApplyAndUndo() async throws {
        let store = SampleStore()
        let start = try await store.items(in: SampleStore.inboxID)
        var rows = start.map(Row.init)
        rows[0].setList("school")
        rows[1].setKeep(false)
        let result = try await store.apply(Array(rows.prefix(2)), inbox: SampleStore.inboxID, options: .init())
        XCTAssertEqual(result.kept, 1)
        XCTAssertEqual(result.removed, 1)
        let after = try await store.items(in: SampleStore.inboxID)
        XCTAssertEqual(after.count, start.count - 2)
        let restored = try await store.undo()
        XCTAssertEqual(restored, 2)
        let back = try await store.items(in: SampleStore.inboxID)
        XCTAssertEqual(back, start)
    }

    #if canImport(ObjectiveC)
    func testDatesAreReadFromText() {
        // The detector works from the real current date, so these use dates relative to today.
        let now = Date(), cal = Calendar.current
        XCTAssertEqual(Dates.mentioned(in: "Practice tomorrow", now: now), Dates.day(1, from: now, calendar: cal))
        XCTAssertNil(Dates.mentioned(in: "Buy oat milk", now: now))
        XCTAssertNil(Dates.mentioned(in: "Photos from January 5, 2001", now: now))
    }
    #endif
}
