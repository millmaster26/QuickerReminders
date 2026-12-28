import Foundation

public enum Dates {
    /// The day of `day` with the time of day of `time`.
    public static func combine(day: Date, time: Date, calendar: Calendar = .current) -> Date {
        let t = calendar.dateComponents([.hour, .minute], from: time)
        return calendar.date(bySettingHour: t.hour ?? 0, minute: t.minute ?? 0, second: 0, of: day) ?? day
    }

    /// The first Monday after today.
    public static func nextMonday(after now: Date, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.nextDate(after: today, matching: DateComponents(weekday: 2), matchingPolicy: .nextTime) ?? today
    }

    public static func day(_ offset: Int, from now: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) ?? now
    }

    #if canImport(ObjectiveC)
    /// A date written in the reminder itself, such as "Friday" or "Jan 6". Past dates are ignored.
    /// Dates are read by this rule and never guessed by the AI.
    public static func mentioned(in text: String, now: Date, calendar: Calendar = .current) -> Date? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return nil }
        let today = calendar.startOfDay(for: now)
        let matches = detector.matches(in: text, options: [], range: NSRange(text.startIndex..., in: text))
        return matches.compactMap { $0.date }.first { $0 >= today }.map { calendar.startOfDay(for: $0) }
    }
    #endif
}
