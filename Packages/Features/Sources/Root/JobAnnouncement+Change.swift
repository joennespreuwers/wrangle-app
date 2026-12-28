import Core
import WrangleAPI

extension JobAnnouncement {
    /// `nil` when the change isn't worth a notification. A run that was over when the app connected isn't news.
    init?(from old: Job, to new: Job) {
        guard old.isActive, !new.isActive else {
            return nil
        }

        let details: (title: String, message: String)? = switch new.state {
        case .finished where new.isSafeToFormat:
            ("\(new.title) is safe to format", new.verdict?.countedCopies == 1
                ? "There’s one verified copy."
                : "Every copy is verified, on separate drives.")

        case .finished where new.isFolderCopied:
            ("\(new.title) is copied and verified", "That’s one folder. Don’t format the card yet.")

        case .finished:
            ("\(new.title) isn’t safe to format", new.verdict?.reasons.first?.engineMessage ?? "See the report.")

        case .paused:
            ("\(new.title) is paused", new.reason?.engineMessage ?? "Resume it to continue.")

        case .refused:
            ("\(new.title) wasn’t copied", new.refusal?.message.engineMessage ?? "The engine refused it.")

        case .error:
            ("\(new.title) stopped", new.reason?.engineMessage ?? "Something went wrong.")

        case .cancelled, .preparing, .running, .pausing, .unrecognized:
            nil
        }
        guard let details else {
            return nil
        }

        self.init(
            jobID: new.id,
            title: details.title,
            message: details.message
        )
    }
}
