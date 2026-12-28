import Core

/// How far a card that's plugged in has come.
enum CardStatus: Equatable {
    /// The daemon is still looking.
    case checking
    /// Nobody could tell. That's never a reason to format it.
    case unknown(String)
    case notOffloaded(files: UInt64)
    case active(Job)
    /// Paused, or ended with something left to do.
    case unfinished(Job)
    /// Offloaded, but not to enough separate drives.
    case notSafe(Job)
    case safe(Job)

    /// - Parameters:
    ///   - recognition: What the daemon said about the card's contents. `nil` while it's still looking.
    init(
        mount: String,
        jobs: [Job],
        recognition: CardRecognition?
    ) {
        let ownJobs = jobs.filter({ $0.source == mount })
        if let active = ownJobs.first(where: \.isActive) {
            self = .active(active)
            return
        }

        guard let recognition else {
            self = .checking
            return
        }

        switch recognition {
        case let .contents(files, sameContents):
            // Only an offload of exactly these files counts. The same card can have been filled again since.
            let matches = jobs.filter({ sameContents.contains($0.id) })
            if let safe = matches.first(where: \.isSafeToFormat) {
                self = .safe(safe)
            } else if let latest = ownJobs.first, latest.canResume {
                self = .unfinished(latest)
            } else if let match = matches.first {
                self = .notSafe(match)
            } else {
                self = .notOffloaded(files: files)
            }

        case let .failed(message):
            self = if let latest = ownJobs.first, latest.canResume {
                .unfinished(latest)
            } else {
                .unknown(message)
            }
        }
    }
}

/// The daemon's answer to "have you seen exactly these files before?".
enum CardRecognition: Equatable {
    case contents(files: UInt64, sameContents: [Job.ID])
    case failed(String)
}
