import Foundation

public struct ApplyOptions: Sendable {
    /// Also flag every reminder that is kept.
    public var flagKept: Bool
    public init(flagKept: Bool = false) { self.flagKept = flagKept }
}

public struct ApplyResult: Sendable {
    public var kept = 0
    public var removed = 0
    /// Reminders that could not be changed, in words for the person.
    public var problems: [String] = []
    /// Rows that were applied.
    public var done: Set<String> = []
    public init() {}
}

/// Where reminders come from. The app has one for Reminders and one with samples.
@MainActor public protocol ReminderStore: AnyObject {
    func connect() async throws
    func lists() -> [ReminderList]
    func items(in listID: String) async throws -> [ReminderItem]
    func apply(_ rows: [Row], inbox: String, options: ApplyOptions) async throws -> ApplyResult
    var canUndo: Bool { get }
    /// Puts back the last batch. Returns how many reminders were restored.
    func undo() async throws -> Int
}

public struct StoreError: LocalizedError, Equatable {
    public var message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}
