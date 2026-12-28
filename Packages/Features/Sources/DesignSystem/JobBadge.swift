import Core
import SwiftUI

/// The state of a job at a glance. The shape differs as well as the color.
public struct JobBadge: View {
    private let job: Job

    public init(job: Job) {
        self.job = job
    }

    public var body: some View {
        Image(systemName: symbol)
            .foregroundStyle(color)
            .frame(width: 18)
            .accessibilityLabel(label)
            .help(label)
    }

    private var symbol: String {
        if job.isSafeToFormat {
            return "checkmark.shield.fill"
        }
        if job.isFolderCopied {
            return "checkmark.circle.fill"
        }

        return switch job.state {
        case .preparing, .running, .pausing:
            "arrow.triangle.2.circlepath"

        case .paused:
            "pause.circle.fill"

        case .finished:
            "exclamationmark.triangle.fill"

        case .refused, .cancelled, .error, .unrecognized:
            "xmark.octagon.fill"
        }
    }

    private var color: Color {
        if job.isSafeToFormat {
            return .green
        }
        if job.isFolderCopied {
            return .accentColor
        }

        return switch job.state {
        case .preparing, .running, .pausing:
            .accentColor

        case .paused, .finished:
            .orange

        case .refused, .error:
            .red

        case .cancelled, .unrecognized:
            .secondary
        }
    }

    private var label: String {
        if job.isSafeToFormat {
            "Safe to format"
        } else if job.isFolderCopied {
            "Folder copied and verified"
        } else if job.state == .finished {
            "Not safe to format"
        } else {
            job.state.title
        }
    }
}
