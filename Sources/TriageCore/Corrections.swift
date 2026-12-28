import Foundation

/// One time the person chose something other than what was suggested.
public struct Correction: Codable, Hashable, Sendable {
    public var date: Date
    public var title: String
    public var field: Field
    public var suggested: String
    public var chosen: String

    public init(date: Date, title: String, field: Field, suggested: String, chosen: String) {
        self.date = date
        self.title = title
        self.field = field
        self.suggested = suggested
        self.chosen = chosen
    }

    /// Everything the person overrode in these rows. Dates are left out, because they come from a rule that does not learn.
    public static func find(in rows: [Row], lists: [ReminderList], now: Date) -> [Correction] {
        func name(_ id: String?) -> String { lists.first { $0.id == id }?.title ?? "inbox" }
        return rows.flatMap { row -> [Correction] in
            guard let s = row.suggestion else { return [] }
            let d = row.decision, title = String(row.item.title.prefix(80))
            var out: [Correction] = []
            if s.keep != d.keep {
                out.append(.init(date: now, title: title, field: .keep, suggested: s.keep ? "keep" : "remove", chosen: d.keep ? "keep" : "remove"))
            }
            // The rest only means something for reminders that stay.
            guard d.keep else { return out }
            if s.effort != d.effort {
                out.append(.init(date: now, title: title, field: .effort, suggested: String(s.effort.rawValue), chosen: String(d.effort.rawValue)))
            }
            if s.listID != d.listID {
                out.append(.init(date: now, title: title, field: .list, suggested: name(s.listID), chosen: name(d.listID)))
            }
            return out
        }
    }

    public var sentence: String { "\"\(title)\": \(field.rawValue) should be \(chosen), not \(suggested)" }
}

/// Corrections in a file on this Mac. Only the newest are kept.
public struct CorrectionStore {
    public static let limit = 200
    public let file: URL
    public private(set) var all: [Correction]

    public init(file: URL) {
        self.file = file
        all = (try? JSONDecoder().decode([Correction].self, from: Data(contentsOf: file))) ?? []
    }

    public mutating func add(_ new: [Correction]) throws {
        guard !new.isEmpty else { return }
        all = Array((all + new).suffix(Self.limit))
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(all).write(to: file, options: .atomic)
    }

    public mutating func clear() throws {
        all = []
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
    }
}
