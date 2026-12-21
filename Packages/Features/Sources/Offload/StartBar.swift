import DesignSystem
import SwiftUI

struct StartBar: View {
    private let model: OffloadModel

    init(model: OffloadModel) {
        self.model = model
    }

    var body: some View {
        HStack {
            Text(summary)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Start Offload") {
                Task {
                    await model.start()
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(!model.canStart)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(.bar)
        .overlay(alignment: .top) {
            Divider()
        }
    }

    private var summary: String {
        switch model.planState {
        case .incomplete:
            "Choose a card and at least one destination."

        case .planning:
            "Checking…"

        case let .ready(plan, _):
            """
            \(plan.files.formatted()) files, \(plan.bytes.byteText), to \(plan.roots.count) \
            \(plan.roots.count == 1 ? "destination" : "destinations")
            """

        case .failed:
            "The check failed."
        }
    }
}
