import SwiftUI
import TriageCore

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    private var showingError: Binding<Bool> {
        Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })
    }

    var body: some View {
        Group {
            switch model.phase {
            case .welcome: WelcomeView()
            case .connecting: ProgressView("Opening your reminders")
            case .ready: SortingView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert("Something needs your attention", isPresented: showingError) {
            Button("OK") {}
        } message: {
            Text(model.error ?? "")
        }
    }
}

struct WelcomeView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "checklist").font(.system(size: 56, weight: .light)).foregroundStyle(.tint)
            VStack(spacing: 8) {
                Text("Sort your reminders in one pass").font(.largeTitle.weight(.semibold))
                Text("See your whole inbox on one screen, set effort, dates and lists, then update Reminders all at once.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 440)
            }
            VStack(spacing: 10) {
                Button("Use My Reminders") { Task { await model.open(samples: false) } }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                Button("Try With Samples") { Task { await model.open(samples: true) } }
            }
            .controlSize(.large)
            Text("Everything stays on this Mac. Nothing changes until you choose Apply.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(40)
    }
}

struct SortingView: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirming = false
    @FocusState private var listFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            if model.usingSamples { samplesBar }
            if model.rows.isEmpty {
                ContentUnavailableView("Inbox Empty", systemImage: "checkmark.circle",
                                       description: Text("New reminders in this list will show up here."))
                    .frame(maxHeight: .infinity)
            } else {
                list
            }
            Divider()
            footer
        }
        .toolbar { toolbar }
        .navigationTitle("Quicker Reminders")
        .navigationSubtitle(model.rows.count == 1 ? "1 reminder" : "\(model.rows.count) reminders")
        .confirmationDialog(removeTitle, isPresented: $confirming) {
            Button("Apply") { Task { await model.apply() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They move to the list \"\(AppleStore.removedTitle)\", so you can still get them back.")
        }
    }

    private var removeTitle: String {
        model.removing == 1 ? "Remove 1 reminder?" : "Remove \(model.removing) reminders?"
    }

    private var samplesBar: some View {
        HStack {
            Text("These are sample reminders. Your own are not touched.")
            Spacer()
            Button("Close Samples") { model.leaveSamples() }.disabled(model.applying)
        }
        .padding(.horizontal, 20).padding(.vertical, 8)
        .background(Color.secondary.opacity(0.12))
    }

    private var list: some View {
        List(selection: $model.selection) {
            ForEach(model.rows) { row in RowView(row: row).tag(row.id) }
        }
        .listStyle(.inset)
        .focused($listFocused)
        .onAppear { listFocused = true }
        .disabled(model.applying)
        .onKeyPress(characters: CharacterSet(charactersIn: "x0123tmn"), phases: .down) { press in
            guard press.modifiers.isEmpty else { return .ignored }
            return key(press.characters) ? .handled : .ignored
        }
    }

    private func key(_ c: String) -> Bool {
        guard let id = model.selection else { return false }
        switch c {
        case "x": model.edit(id) { $0.setKeep(!$0.decision.keep) }
        case "0", "1", "2", "3": model.edit(id) { $0.setEffort(Effort(rawValue: Int(c) ?? 0) ?? .none) }
        case "t": model.edit(id) { $0.setDue(Dates.day(0, from: Date())) }
        case "m": model.edit(id) { $0.setDue(Dates.day(1, from: Date())) }
        case "n": model.edit(id) { $0.setDue(nil) }
        default: return false
        }
        return true
    }

    private var inbox: Binding<String> {
        Binding(get: { model.inboxID ?? "" }, set: { id in Task { await model.chooseInbox(id) } })
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Picker("Inbox", selection: inbox) {
                ForEach(model.lists) { list in Text(list.title).tag(list.id) }
            }
            .disabled(model.usingSamples || model.applying)
            .help("The list to sort")
        }
        ToolbarItem(placement: .primaryAction) {
            if let n = model.suggested {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Suggesting, \(n) done").monospacedDigit()
                    Button("Stop") { model.stopSuggesting() }
                }
                .padding(.horizontal, 6)
            } else {
                Button("Suggest", systemImage: "sparkles") { model.suggest() }
                    .labelStyle(.titleAndIcon)
                    .disabled(model.applying || !model.rows.contains { $0.suggestion == nil })
                    .help("Suggest effort, dates and lists")
            }
        }
    }

    private var unavailable: String? {
        if case .unavailable(let why) = Suggester.status { return why }
        return nil
    }

    private var footer: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                if let message = model.message {
                    HStack(spacing: 10) {
                        Text(message)
                        if model.canUndo {
                            Button("Undo") { Task { await model.undo() } }.buttonStyle(.link).disabled(model.applying)
                        }
                    }
                } else if let unavailable {
                    Text(unavailable)
                }
                Text("Keys: X keep or remove, 0 to 3 effort, T today, M tomorrow, N no date").foregroundStyle(.secondary)
            }
            .font(.callout)
            Spacer()
            if model.applying { ProgressView().controlSize(.small) }
            Button(applyTitle) {
                if model.removing > 0 { confirming = true } else { Task { await model.apply() } }
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(model.pending.isEmpty || model.applying)
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
    }

    private var applyTitle: String {
        if model.applying { return "Applying" }
        let n = model.pending.count
        if n == 0 { return "No Changes" }
        return n == 1 ? "Apply to 1 Reminder" : "Apply to \(n) Reminders"
    }
}
