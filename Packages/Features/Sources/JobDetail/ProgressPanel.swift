import Core
import DesignSystem
import SwiftUI
import WrangleAPI

struct ProgressPanel: View {
    private let job: Job

    init(job: Job) {
        self.job = job
    }

    var body: some View {
        Panel("Progress") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 20) {
                    ForEach(Self.stages, id: \.self) { stage in
                        stageLabel(stage)
                    }
                }

                if let progress = job.progress, progress.totalBytes > 0 {
                    ProgressView(
                        value: fraction(of: progress),
                        label: {
                            Text(job.state == .pausing ? "Pausing after the current step…" : progress.stage.activity)
                        },
                        currentValueLabel: {
                            Text(details(of: progress))
                                .monospacedDigit()
                        }
                    )
                } else {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .accessibilityLabel(job.stage?.activity ?? "Preparing")
                }
            }
        }
    }

    private static let stages = [Stage.scan, .preflight, .copy, .verify]

    private func stageLabel(_ stage: Stage) -> some View {
        let current = job.stage.flatMap(Self.stages.firstIndex(of:)) ?? 0
        let index = Self.stages.firstIndex(of: stage) ?? 0
        let isDone = index < current
        let isCurrent = index == current

        return Label(
            stage.title,
            systemImage: isDone ? "checkmark.circle.fill" : isCurrent ? "circle.dotted.circle" : "circle"
        )
        .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
        .fontWeight(isCurrent ? .semibold : .regular)
        .accessibilityValue(isDone ? "Done" : isCurrent ? "Now" : "Later")
    }

    private func fraction(of progress: JobProgress) -> Double {
        min(Double(progress.doneBytes) / Double(progress.totalBytes), 1)
    }

    private func details(of progress: JobProgress) -> String {
        var parts = [
            "\(progress.doneBytes.byteText) of \(progress.totalBytes.byteText)",
            progress.bytesPerSec.speedText
        ]
        if let etaSecs = progress.etaSecs, etaSecs > 0 {
            parts.append("\(etaSecs.durationText) left")
        }
        return parts.joined(separator: " · ")
    }
}

private extension Stage {
    var activity: String {
        switch self {
        case .scan:
            "Scanning the card"

        case .preflight:
            "Checking the drives"

        case .copy:
            "Copying"

        case .verify:
            "Reading back and verifying"

        case .done:
            "Finishing"

        case let .unrecognized(name):
            name.capitalized
        }
    }
}
