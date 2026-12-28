import Foundation
import TriageCore

/// EventKit cannot set flags, so this asks the Reminders app to do it.
enum Flags {
    static func set(_ ids: [String], inList list: String) async throws {
        // Only plain identifiers go into the script. The list name is passed separately.
        let safe = ids.filter { $0.range(of: "^[A-Za-z0-9-]+$", options: .regularExpression) != nil }
        for start in stride(from: 0, to: safe.count, by: 15) {
            let chunk = safe[start..<min(start + 15, safe.count)]
            let match = chunk.map { "id is \"x-apple-reminder://\($0)\"" }.joined(separator: " or ")
            let script = """
            on run argv
                set listName to item 1 of argv
                with timeout of 600 seconds
                    tell application "Reminders"
                        set flagged of (every reminder of list listName whose \(match)) to true
                    end tell
                end timeout
            end run
            """
            try await run(script, list)
        }
    }

    private static func run(_ script: String, _ argument: String) async throws {
        try await Task.detached {
            let p = Process()
            let err = Pipe()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            p.arguments = ["-e", script, argument]
            p.standardOutput = FileHandle.nullDevice
            p.standardError = err
            try p.run()
            let text = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            p.waitUntilExit()
            guard p.terminationStatus == 0 else {
                if text.contains("-1743") {
                    throw StoreError("macOS did not allow Quicker Reminders to set flags. Allow it in System Settings, Privacy & Security, Automation, or turn off flags in Settings. Nothing was moved.")
                }
                throw StoreError("Flags could not be set, so nothing was moved. \(text.trimmingCharacters(in: .whitespacesAndNewlines))")
            }
        }.value
    }
}
