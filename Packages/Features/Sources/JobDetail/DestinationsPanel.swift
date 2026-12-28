import Core
import DesignSystem
import SwiftUI
import WrangleAPI

struct DestinationsPanel: View {
    private let report: JobReport
    private let model: JobDetailModel

    init(report: JobReport, model: JobDetailModel) {
        self.report = report
        self.model = model
    }

    var body: some View {
        Panel("Destinations") {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(report.destinations, id: \.root) { destination in
                    row(destination)
                }
            }
        }
    }

    private func row(_ destination: DestinationResult) -> some View {
        HStack(alignment: .top) {
            Image(systemName: isComplete(destination) ? "checkmark.circle.fill" : "xmark.octagon.fill")
                .foregroundStyle(isComplete(destination) ? .green : .red)
                .accessibilityLabel(isComplete(destination) ? "Complete" : "Incomplete")

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: destination.root)
                    .font(.body.monospaced())
                    .textSelection(.enabled)

                Text(details(of: destination))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Show in Finder", systemImage: "magnifyingglass") {
                model.reveal([destination.root])
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
        }
    }

    private func isComplete(_ destination: DestinationResult) -> Bool {
        destination.state == .active && destination.failedFiles == 0 && destination.verifiedFiles == report.files.count
    }

    private func details(of destination: DestinationResult) -> String {
        var parts = ["\(destination.verifiedFiles) of \(report.files.count) files verified"]
        if destination.failedFiles > 0 {
            parts.append("\(destination.failedFiles) failed")
        }
        parts.append(destination.mhl.isEmpty ? "no MHL" : "MHL written")
        switch destination.state {
        case .active:
            break

        case .lost:
            parts.append("drive lost: \(destination.reason?.lostDriveReason(root: destination.root) ?? "no reason given")")

        case .full:
            parts.append("drive full")

        case let .unrecognized(state):
            parts.append(state)
        }
        return parts.joined(separator: " · ")
    }
}
