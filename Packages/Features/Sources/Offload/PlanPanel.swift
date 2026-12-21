import Core
import DesignSystem
import SwiftUI
import WrangleAPI

/// What will happen, before anything is written.
struct PlanPanel: View {
    private let model: OffloadModel

    init(model: OffloadModel) {
        self.model = model
    }

    var body: some View {
        switch model.planState {
        case .incomplete:
            EmptyView()

        case .planning:
            Panel("Check") {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)

                    Text("Scanning the card and checking the drives…")
                        .foregroundStyle(.secondary)
                }
            }

        case let .ready(plan, _):
            Panel("Check") {
                PlanDetails(plan: plan)
            }

        case let .failed(message):
            Panel("Check") {
                HStack(alignment: .top) {
                    MessageRow(message, level: .problem)

                    Spacer()

                    Button("Try Again", action: model.retry)
                }
            }
        }
    }
}

private struct PlanDetails: View {
    private let plan: Plan

    init(plan: Plan) {
        self.plan = plan
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            folders

            if let refusal = plan.refusal {
                MessageRow(refusal.message.capitalizedSentence, level: .problem)
            }

            ForEach(plan.warnings.map(\.message), id: \.self) { message in
                MessageRow(message, level: .warning)
            }

            ForEach(plan.notes, id: \.self) { note in
                MessageRow(note.capitalizedSentence, level: .warning)
            }

            if plan.refusal == nil, plan.warnings.isEmpty, plan.notes.isEmpty {
                Label(
                    title: {
                        Text("Every check passed.")
                    },
                    icon: {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .accessibilityHidden(true)
                    }
                )
            }
        }
    }

    private var folders: some View {
        ForEach(plan.roots, id: \.self) { root in
            Label(
                title: {
                    Text(verbatim: root)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                },
                icon: {
                    Image(systemName: "folder")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            )
        }
    }
}
