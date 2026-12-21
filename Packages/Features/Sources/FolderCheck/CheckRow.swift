import DesignSystem
import SwiftUI
import WrangleAPI

struct CheckRow: View {
    private let check: VerifyTask
    private let model: FolderCheckModel

    init(check: VerifyTask, model: FolderCheckModel) {
        self.check = check
        self.model = model
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                status

                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: check.path)
                        .fontWeight(.medium)
                        .textSelection(.enabled)

                    Text(summary)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if check.state == .running {
                    Button("Stop") {
                        Task {
                            await model.cancel(check)
                        }
                    }
                }
            }

            ForEach(problems.prefix(Self.limit), id: \.self) { problem in
                MessageRow(problem, level: .problem)
            }

            if problems.count > Self.limit {
                Text("And \(problems.count - Self.limit) more")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private static let limit = 100

    @ViewBuilder
    private var status: some View {
        switch check.state {
        case .running:
            ProgressView()
                .controlSize(.small)

        case .ok:
            Image(systemName: "checkmark.seal.fill")
                .foregroundStyle(.green)
                .accessibilityLabel("Every file matches")

        case .mismatch, .error, .unrecognized:
            Image(systemName: "xmark.octagon.fill")
                .foregroundStyle(.red)
                .accessibilityLabel("Problem")

        case .cancelled:
            Image(systemName: "minus.circle")
                .foregroundStyle(.secondary)
                .accessibilityLabel("Stopped")
        }
    }

    private var summary: String {
        switch check.state {
        case .running:
            "\(check.filesDone.formatted()) files checked"

        case .ok:
            "Every file matches its MHL (\((check.result?.verified ?? check.filesDone).formatted()) files)"

        case .mismatch:
            "Doesn’t match its MHL. \((check.result?.verified ?? 0).formatted()) files are fine."

        case .error:
            check.error ?? "The check failed."

        case .cancelled:
            "Stopped, without a result"

        case let .unrecognized(state):
            state
        }
    }

    private var problems: [String] {
        guard let result = check.result else {
            return []
        }

        return result.missing.map({ "Missing: \($0)" })
            + result.hashMismatches.map({ "Changed: \($0.path) (\($0.format) is \($0.actual), not \($0.expected))" })
            + result.sizeMismatches.map({ "Size differs: \($0.path)" })
            + result.readErrors.map({ "Can’t read: \($0.path) (\($0.error))" })
            + result.unverifiable.map({ "No usable hash: \($0)" })
            + result.newFiles.map({ "Not in the MHL: \($0)" })
            + result.chainIssues
            + result.referenceIssues
    }
}
