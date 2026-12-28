// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "QuickerReminders",
    platforms: [.macOS(.v14)],
    targets: [
        // Rules and data types. No interface code, and no access to Reminders.
        .target(name: "TriageCore"),
        // The Mac app.
        .executableTarget(name: "QuickerReminders", dependencies: ["TriageCore"]),
        .testTarget(name: "TriageCoreTests", dependencies: ["TriageCore"]),
    ]
)
