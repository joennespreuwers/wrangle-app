import Core
import DesignSystem
import SwiftUI
import WrangleAPI

/// The card, how far it has come, and what to do next.
struct CardSection: View {
    private let model: MenuBarModel
    private let card: Drive
    private let status: CardStatus
    private let onOpenJob: (Job.ID) -> Void

    init(
        model: MenuBarModel,
        card: Drive,
        status: CardStatus,
        onOpenJob: @escaping (Job.ID) -> Void
    ) {
        self.model = model
        self.card = card
        self.status = status
        self.onOpenJob = onOpenJob
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                symbol

                VStack(alignment: .leading, spacing: 4) {
                    Text(card.name)
                        .font(.title3.bold())

                    Text(summary)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if case let .active(job) = status {
                progress(of: job)
            }

            HStack {
                Spacer()

                actions
            }
        }
    }

    // MARK: - Summary

    private var symbol: some View {
        Image(systemName: MenuBarIcon(status: status).symbol)
            .font(.system(size: 34))
            .foregroundStyle(color)
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)
    }

    private var color: Color {
        switch status {
        case .safe:
            .green

        case .active:
            .accentColor

        case .unfinished, .notSafe:
            .orange

        case .checking, .unknown, .notOffloaded, .partlyCopied:
            .secondary
        }
    }

    private var summary: String {
        switch status {
        case .checking:
            return "Checking what’s on the card. Don’t format it."

        case let .unknown(reason):
            return "Don’t format it. \(reason)"

        case let .notOffloaded(files):
            // A folder on it can have been copied, so this is about the card as a whole.
            let count = "\(files.formatted()) \(files == 1 ? "file" : "files")"
            return "Wrangle hasn’t copied this whole card yet (\(count)). Don’t format it."

        case let .partlyCopied(job):
            return "\(job.title) is copied and verified. The rest of the card isn’t, so don’t format it."

        case .active:
            return "The offload is still going. Don’t remove the card."

        case let .unfinished(job):
            let reason = job.state == .paused ? "The offload is paused." : "The offload didn’t finish."
            return "\(reason) Don’t format it."

        case let .notSafe(job):
            let reason = job.verdict?.reasons.first?.engineMessage ?? "There aren’t enough verified copies"
            return "Not safe to format. \(reason)."

        case let .safe(job):
            let drives = model.copies(of: job).formatted(.list(type: .and))
            let date = job.createdAt?.formatted(date: .abbreviated, time: .shortened)
            let copies = job.verdict?.countedCopies == 1 ? "one verified copy, the only one," : "a verified copy"
            return "Safe to format. Every file on this card has \(copies)"
                + (drives.isEmpty ? "" : " on \(drives)")
                + (date.map({ ", made \($0)." }) ?? ".")
        }
    }

    // MARK: - Progress

    private func progress(of job: Job) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let progress = job.progress, progress.totalBytes > 0 {
                Text("""
                \(progress.stage.title) · \(progress.doneBytes.byteText) of \(progress.totalBytes.byteText)
                """)
                .fontWeight(.medium)
                .monospacedDigit()

                HStack(spacing: 12) {
                    ProgressView(value: min(Double(progress.doneBytes) / Double(progress.totalBytes), 1))
                        .accessibilityLabel(progress.stage.title)

                    if let seconds = progress.etaSecs, seconds > 0 {
                        Text("\(seconds.durationText) left")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            } else {
                Text(job.stage?.title ?? job.state.title)
                    .fontWeight(.medium)

                ProgressView()
                    .progressViewStyle(.linear)
                    .accessibilityHidden(true)
            }

            Text("Every copy is read back and compared with the card. You can close this; it carries on.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Actions

    @ViewBuilder
    private var actions: some View {
        switch status {
        case .checking:
            ProgressView()
                .controlSize(.small)

        case .notOffloaded, .unknown:
            copyActions

        case let .partlyCopied(job):
            showInFinder(job)

            Button("Eject") {
                Task {
                    await model.eject(card)
                }
            }
            .disabled(model.isBusy)

            copyActions

        case let .active(job):
            showInFinder(job)

            Button("Pause") {
                Task {
                    await model.pause(job)
                }
            }
            .disabled(!job.canPause || model.isBusy)

        case let .unfinished(job):
            Button("Details…") {
                onOpenJob(job.id)
            }

            Button("Resume") {
                Task {
                    await model.resume(job)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.isBusy)

        case let .notSafe(job):
            Button("Details…") {
                onOpenJob(job.id)
            }

            copyActions

        case let .safe(job):
            showInFinder(job)

            Button("Eject") {
                Task {
                    await model.eject(card)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.isBusy)
        }
    }

    @ViewBuilder
    private var copyActions: some View {
        if model.project == nil {
            Button("Open Project…") {
                Task {
                    await model.openProject()
                }
            }

            Button("New Project…", action: model.startNewProject)
                .buttonStyle(.borderedProminent)
                .disabled(model.workingDrive == nil)
                .help(model.workingDrive == nil ? "Choose a working drive first" : "")
        } else {
            Button("Add to Project…", action: model.addToProject)
                .buttonStyle(.borderedProminent)
                .disabled(model.workingDrive == nil)
                .help(model.workingDrive == nil ? "Plug in the working drive first" : "")
        }
    }

    @ViewBuilder
    private func showInFinder(_ job: Job) -> some View {
        if !model.roots(of: job).isEmpty {
            Button("Show in Finder") {
                model.reveal(job)
            }
        }
    }
}
