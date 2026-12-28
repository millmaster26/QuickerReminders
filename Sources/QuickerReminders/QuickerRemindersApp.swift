import SwiftUI
import TriageCore

@main struct QuickerRemindersApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        Window("Quicker Reminders", id: "main") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 860, minHeight: 480)
                .task { await model.start() }
        }
        .defaultSize(width: 1040, height: 720)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Reload Inbox") { Task { await model.reload() } }
                    .keyboardShortcut("r")
                    .disabled(model.phase != .ready || model.applying)
                Button("Undo Last Apply") { Task { await model.undo() } }
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                    .disabled(!model.canUndo || model.applying)
            }
        }

        Settings { SettingsView().environmentObject(model) }
    }
}
