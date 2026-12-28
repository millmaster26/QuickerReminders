import Foundation

/// How much work a reminder is. Raw values match the number of ! marks Reminders shows.
public enum Effort: Int, Codable, CaseIterable, Sendable {
    case none = 0, low, medium, high

    public var marks: String { self == .none ? "–" : String(repeating: "!", count: rawValue) }

    /// The number Reminders stores: 1 is !!!, 5 is !!, 9 is !, and 0 is no priority.
    public var priority: Int {
        switch self {
        case .none: return 0
        case .low: return 9
        case .medium: return 5
        case .high: return 1
        }
    }

    public init(priority: Int) {
        switch priority {
        case 1...4: self = .high
        case 5: self = .medium
        case 6...9: self = .low
        default: self = .none
        }
    }
}

public struct ReminderList: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var title: String
    /// The account the list belongs to, such as iCloud.
    public var account: String

    public init(id: String, title: String, account: String = "") {
        self.id = id
        self.title = title
        self.account = account
    }
}

/// A reminder as it was read.
public struct ReminderItem: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var notes: String
    public var effort: Effort
    public var due: Date?
    /// True when the due date also has a time of day.
    public var dueHasTime: Bool
    public var repeats: Bool

    public init(id: String, title: String, notes: String = "", effort: Effort = .none,
                due: Date? = nil, dueHasTime: Bool = false, repeats: Bool = false) {
        self.id = id
        self.title = title
        self.notes = notes
        self.effort = effort
        self.due = due
        self.dueHasTime = dueHasTime
        self.repeats = repeats
    }
}

/// What should happen to one reminder.
public struct Decision: Hashable, Sendable {
    public var keep: Bool
    public var effort: Effort
    /// Only the day matters. A time that was already set is kept.
    public var due: Date?
    /// Nil leaves the reminder in the inbox.
    public var listID: String?

    public init(keep: Bool = true, effort: Effort = .none, due: Date? = nil, listID: String? = nil) {
        self.keep = keep
        self.effort = effort
        self.due = due
        self.listID = listID
    }

    /// Leaves the reminder exactly as it is.
    public init(unchanged item: ReminderItem) {
        self.init(keep: true, effort: item.effort, due: item.due, listID: nil)
    }
}

public enum Field: String, Codable, CaseIterable, Sendable { case keep, effort, due, list }

/// One line on the sorting screen.
public struct Row: Identifiable, Sendable {
    public let item: ReminderItem
    public private(set) var decision: Decision
    /// What was suggested, to compare with what the person chose.
    public private(set) var suggestion: Decision?
    public private(set) var reason: String = ""
    /// Fields the person set by hand. A suggestion never overwrites these.
    public private(set) var touched: Set<Field> = []

    public var id: String { item.id }

    public init(_ item: ReminderItem) {
        self.item = item
        decision = Decision(unchanged: item)
    }

    public mutating func setKeep(_ v: Bool) { decision.keep = v; touched.insert(.keep) }
    public mutating func setEffort(_ v: Effort) { decision.effort = v; touched.insert(.effort) }
    public mutating func setList(_ v: String?) { decision.listID = v; touched.insert(.list) }
    public mutating func setDue(_ v: Date?) {
        // Reminders does not allow a repeating reminder without a date.
        if v == nil && item.repeats { return }
        decision.due = v
        touched.insert(.due)
    }

    public mutating func suggest(_ s: Decision, reason: String) {
        var s = s
        if s.due == nil && item.repeats { s.due = item.due }
        suggestion = s
        self.reason = reason
        if !touched.contains(.keep) { decision.keep = s.keep }
        if !touched.contains(.effort) { decision.effort = s.effort }
        if !touched.contains(.due) { decision.due = s.due }
        if !touched.contains(.list) { decision.listID = s.listID }
    }

    /// True when applying would do something.
    public func changes(calendar: Calendar = .current) -> Bool {
        !decision.keep || decision.listID != nil || decision.effort != item.effort || dueChanged(calendar: calendar)
    }

    public func dueChanged(calendar: Calendar = .current) -> Bool {
        switch (decision.due, item.due) {
        case (nil, nil): return false
        case let (a?, b?): return !calendar.isDate(a, inSameDayAs: b)
        default: return true
        }
    }
}
