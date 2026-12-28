import Foundation
import TriageCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Makes suggestions on this Mac. Dates come from a rule. Everything else comes from Apple's on-device model, when there is one.
@MainActor struct Suggester {
    enum Status: Equatable {
        case ready
        case unavailable(String)
    }

    static var status: Status {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return .ready
            case .unavailable(.appleIntelligenceNotEnabled):
                return .unavailable("Turn on Apple Intelligence in System Settings to get suggestions.")
            case .unavailable(.modelNotReady):
                return .unavailable("Apple's model is still downloading. Suggestions will work when it is done.")
            case .unavailable(.deviceNotEligible):
                return .unavailable("This Mac does not support Apple Intelligence. You can still sort by hand.")
            default:
                return .unavailable("Apple's model is not available right now. You can still sort by hand.")
            }
        }
        #endif
        return .unavailable("Suggestions need macOS 26 and Apple Intelligence. You can still sort by hand.")
    }

    let lists: [ReminderList]
    let corrections: [Correction]

    func suggest(_ item: ReminderItem) async -> (Decision, String) {
        var decision = Decision(unchanged: item)
        var reason = ""
        if item.due == nil, let date = Dates.mentioned(in: item.title, now: Date()) {
            decision.due = date
            reason = "Date found in the title"
        }
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), Suggester.status == .ready {
            do {
                let answer = try await ask(item)
                decision.keep = answer.keep
                // Marks the person already set are theirs.
                if item.effort == .none { decision.effort = answer.effort }
                decision.listID = answer.listID
                if !answer.reason.isEmpty { reason = answer.reason }
            } catch {
                // The model can refuse or fail on one reminder. That one is left for the person.
            }
        }
        #endif
        return (decision, reason)
    }

    #if canImport(FoundationModels)
    private struct Answer {
        var keep: Bool
        var effort: Effort
        var listID: String?
        var reason: String
    }

    @available(macOS 26.0, *)
    private func ask(_ item: ReminderItem) async throws -> Answer {
        let labels = SortingPrompt.labels(for: lists)
        let choices: [String] = labels.map { $0.label } + [SortingPrompt.stay]
        let efforts: [String] = ["1", "2", "3"]
        let root = DynamicGenerationSchema(name: "Sorting", properties: [
            DynamicGenerationSchema.Property(name: "reason", schema: DynamicGenerationSchema(type: String.self)),
            DynamicGenerationSchema.Property(name: "keep", schema: DynamicGenerationSchema(type: Bool.self)),
            DynamicGenerationSchema.Property(name: "effort", schema: DynamicGenerationSchema(name: "Effort", anyOf: efforts)),
            DynamicGenerationSchema.Property(name: "list", schema: DynamicGenerationSchema(name: "List", anyOf: choices)),
        ])
        let schema = try GenerationSchema(root: root, dependencies: [])
        // A new session each time, so one reminder does not affect the next.
        let session = LanguageModelSession(instructions: SortingPrompt.instructions(corrections: corrections))
        let response = try await session.respond(to: SortingPrompt.question(for: item), schema: schema,
                                                 options: GenerationOptions(temperature: 0))
        let content = response.content
        let effort = try content.value(String.self, forProperty: "effort")
        let list = try content.value(String.self, forProperty: "list")
        return Answer(keep: try content.value(Bool.self, forProperty: "keep"),
                      effort: Effort(rawValue: Int(effort) ?? 0) ?? .none,
                      listID: labels.first { $0.label == list }?.id,
                      reason: try content.value(String.self, forProperty: "reason"))
    }
    #endif
}
