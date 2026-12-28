import SwiftUI
import TriageCore

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    private var unavailable: String? {
        if case .unavailable(let why) = Suggester.status { return why }
        return nil
    }

    var body: some View {
        Form {
            Section {
                Toggle("Suggest when the inbox opens", isOn: $model.autoSuggest)
                if let unavailable { Text(unavailable).font(.callout).foregroundStyle(.secondary) }
            }
            Section {
                Toggle("Flag the reminders I keep", isOn: $model.flagKept)
                Text("Every reminder you keep gets a flag when you apply, including ones that stay in the inbox. macOS asks for permission the first time. Undo does not remove flags.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Corrections remembered", value: "\(model.corrections.all.count)")
                Button("Forget Corrections") { model.forgetCorrections() }.disabled(model.corrections.all.isEmpty)
                Text("When you change a suggestion, the app remembers it on this Mac to make better ones.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
    }
}
