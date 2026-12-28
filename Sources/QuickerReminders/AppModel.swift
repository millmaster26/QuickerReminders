import SwiftUI
import TriageCore

@MainActor final class AppModel: ObservableObject {
    enum Phase { case welcome, connecting, ready }

    @Published private(set) var phase = Phase.welcome
    @Published private(set) var usingSamples = false
    @Published private(set) var lists: [ReminderList] = []
    @Published private(set) var inboxID: String?
    @Published private(set) var rows: [Row] = []
    @Published var selection: String?
    /// How many reminders have been looked at, while suggestions are being made.
    @Published private(set) var suggested: Int?
    @Published private(set) var applying = false
    @Published private(set) var canUndo = false
    /// The last thing that happened, shown at the bottom.
    @Published var message: String?
    @Published var error: String?

    @Published private(set) var corrections = CorrectionStore(file: AppFiles.folder.appendingPathComponent("corrections.json"))

    @AppStorage("inbox") private var savedInbox = ""
    @AppStorage("flagKept") var flagKept = false
    @AppStorage("autoSuggest") var autoSuggest = true
    @AppStorage("connected") private var connectedBefore = false

    private var store: ReminderStore = SampleStore()
    private var suggesting: Task<Void, Never>?
    private var started = false
    /// Reminders flagged since the app opened, so they are not flagged again.
    private var flagged: Set<String> = []

    // MARK: Opening

    func start() async {
        guard !started else { return }
        started = true
        if CommandLine.arguments.contains("--samples") {
            await open(samples: true)
        } else if connectedBefore {
            await open(samples: false)
        }
    }

    func open(samples: Bool) async {
        phase = .connecting
        error = nil
        message = nil
        if samples { store = SampleStore() } else { store = AppleStore() }
        usingSamples = samples
        do {
            try await store.connect()
            lists = store.lists()
            guard !lists.isEmpty else {
                throw StoreError("There are no lists in Reminders yet. Add one there, then try again.")
            }
            if samples {
                inboxID = SampleStore.inboxID
            } else {
                connectedBefore = true
                let last = lists.first { $0.id == savedInbox }
                let named = lists.first { $0.title.caseInsensitiveCompare("Inbox") == .orderedSame }
                inboxID = (last ?? named ?? lists[0]).id
            }
            canUndo = store.canUndo
            phase = .ready
            await reload()
        } catch {
            self.error = error.localizedDescription
            phase = .welcome
        }
    }

    func leaveSamples() {
        stopSuggesting()
        rows = []
        lists = []
        inboxID = nil
        message = nil
        canUndo = false
        usingSamples = false
        phase = .welcome
    }

    func chooseInbox(_ id: String) async {
        guard id != inboxID else { return }
        inboxID = id
        if !usingSamples { savedInbox = id }
        rows = []
        await reload()
    }

    /// Reads the inbox again. Choices made for reminders that are still there are kept.
    func reload() async { await reload(dropping: []) }

    private func reload(dropping done: Set<String>) async {
        guard let inbox = inboxID else { return }
        stopSuggesting()
        do {
            let items = try await store.items(in: inbox)
            guard inbox == inboxID else { return }
            lists = store.lists()
            var old: [String: Row] = [:]
            for row in rows where !done.contains(row.id) { old[row.id] = row }
            // A reminder that was edited in Reminders starts fresh.
            rows = items.map { item in
                if let row = old[item.id], row.item == item { return row }
                return Row(item)
            }
            if !rows.contains(where: { $0.id == selection }) { selection = rows.first?.id }
            if autoSuggest && done.isEmpty { suggest() }
        } catch {
            self.error = error.localizedDescription
        }
    }

    // MARK: Changing rows

    /// Lists a reminder can move to.
    var destinations: [ReminderList] { lists.filter { $0.id != inboxID } }

    func edit(_ id: String?, _ change: (inout Row) -> Void) {
        guard !applying, let i = rows.firstIndex(where: { $0.id == id }) else { return }
        change(&rows[i])
    }

    // MARK: Suggestions

    func suggest() {
        stopSuggesting()
        let waiting = rows.filter { $0.suggestion == nil }.map(\.item)
        guard !waiting.isEmpty else { return }
        let suggester = Suggester(lists: destinations, corrections: usingSamples ? [] : corrections.all)
        suggested = 0
        suggesting = Task {
            for item in waiting {
                let (decision, reason) = await suggester.suggest(item)
                if Task.isCancelled { return }
                if let i = rows.firstIndex(where: { $0.id == item.id }) { rows[i].suggest(decision, reason: reason) }
                suggested = (suggested ?? 0) + 1
            }
            suggested = nil
        }
    }

    func stopSuggesting() {
        suggesting?.cancel()
        suggesting = nil
        suggested = nil
    }

    // MARK: Applying

    private var flagging: Bool { flagKept && !usingSamples }

    /// Rows that Apply would act on.
    var pending: [Row] { rows.filter { $0.changes() || (flagging && !flagged.contains($0.id)) } }
    var removing: Int { rows.filter { !$0.decision.keep }.count }

    func apply() async {
        guard !applying, let inbox = inboxID else { return }
        stopSuggesting()
        let batch = pending
        guard !batch.isEmpty else { return }
        applying = true
        message = nil
        defer { applying = false }
        do {
            let result = try await store.apply(batch, inbox: inbox, options: ApplyOptions(flagKept: flagging))
            canUndo = store.canUndo
            if flagging { flagged.formUnion(result.done) }
            if !usingSamples {
                let learned = Correction.find(in: batch.filter { result.done.contains($0.id) }, lists: lists, now: Date())
                try? corrections.add(learned)
            }
            message = "Updated \(result.kept) and removed \(result.removed)."
            if !result.problems.isEmpty { error = result.problems.prefix(8).joined(separator: "\n") }
            await reload(dropping: result.done)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func undo() async {
        guard canUndo, !applying else { return }
        applying = true
        do {
            let n = try await store.undo()
            message = n == 1 ? "Put back 1 reminder." : "Put back \(n) reminders."
        } catch {
            self.error = error.localizedDescription
        }
        canUndo = store.canUndo
        applying = false
        rows = []
        await reload()
    }

    func forgetCorrections() {
        do { try corrections.clear() } catch { self.error = error.localizedDescription }
    }
}

enum AppFiles {
    static let folder = URL.applicationSupportDirectory.appendingPathComponent("Quicker Reminders", isDirectory: true)
}
