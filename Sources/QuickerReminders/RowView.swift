import SwiftUI
import TriageCore

struct RowView: View {
    @EnvironmentObject private var model: AppModel
    let row: Row
    @State private var pickingDate = false

    private var keep: Bool { row.decision.keep }

    private var effort: Binding<Effort> {
        Binding(get: { row.decision.effort }, set: { v in model.edit(row.id) { $0.setEffort(v) } })
    }
    private var listID: Binding<String?> {
        Binding(get: { row.decision.listID }, set: { v in model.edit(row.id) { $0.setList(v) } })
    }
    private var day: Binding<Date> {
        Binding(get: { row.decision.due ?? Date() }, set: { set($0) })
    }

    var body: some View {
        HStack(spacing: 14) {
            Button { model.edit(row.id) { $0.setKeep(!$0.decision.keep) } } label: {
                Image(systemName: keep ? "checkmark.circle.fill" : "trash.circle.fill")
                    .font(.title2).foregroundStyle(keep ? Color.accentColor : Color.red)
            }
            .buttonStyle(.borderless)
            .help(keep ? "Keeping. Click to remove" : "Removing. Click to keep")
            .accessibilityLabel(keep ? "Keeping" : "Removing")

            VStack(alignment: .leading, spacing: 2) {
                Text(row.item.title.isEmpty ? "Untitled" : row.item.title).strikethrough(!keep).lineLimit(2)
                if !row.item.notes.isEmpty {
                    Text(row.item.notes).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
                if !row.reason.isEmpty {
                    Text(row.reason).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .opacity(keep ? 1 : 0.6)
            .frame(maxWidth: .infinity, alignment: .leading)

            Group {
                Picker("Effort", selection: effort) {
                    ForEach(Effort.allCases, id: \.self) { e in Text(e.marks).tag(e) }
                }
                .pickerStyle(.segmented).frame(width: 150)
                due.frame(width: 130)
                Picker("List", selection: listID) {
                    Text("Leave in inbox").tag(String?.none)
                    Divider()
                    ForEach(model.destinations) { list in Text(list.title).tag(String?.some(list.id)) }
                }
                .frame(width: 170)
            }
            .labelsHidden()
            .disabled(!keep)
        }
        .padding(.vertical, 6)
    }

    private var due: some View {
        Menu {
            Button("Today") { set(Dates.day(0, from: Date())) }
            Button("Tomorrow") { set(Dates.day(1, from: Date())) }
            Button("Next Monday") { set(Dates.nextMonday(after: Date())) }
            Button("Choose a Date") { pickingDate = true }
            Divider()
            Button("No Date") { set(nil) }.disabled(row.item.repeats)
        } label: {
            Text(dueText)
        }
        .accessibilityLabel("Due date")
        .accessibilityValue(dueText)
        .popover(isPresented: $pickingDate) {
            DatePicker("Due date", selection: day, displayedComponents: .date)
                .datePickerStyle(.graphical).labelsHidden().padding()
        }
    }

    private func set(_ date: Date?) { model.edit(row.id) { $0.setDue(date) } }

    private var dueText: String {
        guard let d = row.decision.due else { return "No date" }
        let c = Calendar.current
        if c.isDateInToday(d) { return "Today" }
        if c.isDateInTomorrow(d) { return "Tomorrow" }
        return d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}
