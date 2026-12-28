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
        let roots = job.report?.destinations.map(\.root) ?? []
        let failures = job.issues
            .filter({ $0.kind != .retry })
            .map({ ($0.text(roots: roots), MessageRow.Level.problem) })
        let warnings = job.warnings.map({ ($0.message, MessageRow.Level.warning) })
        let notes = job.notes.map({ ($0.engineMessage, MessageRow.Level.warning) })
        let retries = job.issues
            .filter({ $0.kind == .retry })
            .map({ ($0.text(roots: roots), MessageRow.Level.note) })
        return failures + warnings + notes + retries
    }
}
