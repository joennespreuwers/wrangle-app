import Core
import DesignSystem
import SwiftUI
import WrangleAPI

/// Everything that needs attention, the worst first.
struct ProblemsPanel: View {
    private let job: Job

    init(job: Job) {
        self.job = job
    }

    var body: some View {
        if !messages.isEmpty {
            Panel("Attention") {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(messages.prefix(Self.limit), id: \.text) { message in
                        MessageRow(message.text, level: message.level)
                    }

                    if messages.count > Self.limit {
                        Text("And \(messages.count - Self.limit) more. The report has all of them.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private static let limit = 50

    private var messages: [(text: String, level: MessageRow.Level)] {
        let failures = job.issues.filter({ $0.kind != .retry }).map({ (text($0), MessageRow.Level.problem) })
        let warnings = job.warnings.map({ ($0.message, MessageRow.Level.warning) })
        let notes = job.notes.map({ ($0.capitalizedSentence, MessageRow.Level.warning) })
        let retries = job.issues.filter({ $0.kind == .retry }).map({ (text($0), MessageRow.Level.note) })
        return failures + warnings + notes + retries
    }

    private func text(_ issue: JobIssue) -> String {
        let place = issue.destination.map(destinationName) ?? "the card"
        return switch issue.kind {
        case .destinationLost:
            "\(place.capitalizedSentence) dropped out: \(issue.reason). The other destinations continue."

        case .fileFailed:
            "\(issue.path ?? "A file") failed on \(place): \(issue.reason)"

        case .retry:
            "\(issue.path ?? "A file") is being tried again on \(place): \(issue.reason)"
        }
    }

    private func destinationName(_ index: UInt32) -> String {
        guard let destinations = job.report?.destinations, destinations.indices.contains(Int(index)) else {
            return "destination \(index + 1)"
        }

        return destinations[Int(index)].root
    }
}
