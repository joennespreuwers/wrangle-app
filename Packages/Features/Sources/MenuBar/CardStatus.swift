import Core
import Foundation

/// How far a card that's plugged in has come.
enum CardStatus: Equatable {
    /// The daemon is still looking.
    case checking
    /// Nobody could tell. That's never a reason to format it.
    case unknown(String)
    case notOffloaded(files: UInt64)
    /// A folder on it was copied since it was plugged in, but not the rest.
    case partlyCopied(Job)
    case active(Job)
    /// Paused, or ended with something left to do.
    case unfinished(Job)
    /// Offloaded, but not to enough separate drives.
    case notSafe(Job)
    case safe(Job)

    /// - Parameters:
    ///   - recognition: What the daemon said about the card's contents. `nil` while it's still looking.
    ///   - firstSeen: When this card was plugged in. Offloads from before can be of another card with the same name.
    init(
        mount: String,
        jobs: [Job],
        recognition: CardRecognition?,
        firstSeen: Date? = nil
    ) {
        let ownJobs = jobs.filter({ $0.isFrom(mount) })
        let unfinished = ownJobs.unfinished(on: mount)
        let copiedFolder = ownJobs.first(where: { $0.source != mount && $0.isVerifiedCopy(since: firstSeen) })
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
            } else if let unfinished {
                self = .unfinished(unfinished)
            } else if let match = matches.first {
                self = .notSafe(match)
            } else if let copiedFolder {
                self = .partlyCopied(copiedFolder)
            } else {
                self = .notOffloaded(files: files)
            }

        case let .failed(message):
            self = if let unfinished {
                .unfinished(unfinished)
            } else if let copiedFolder {
                .partlyCopied(copiedFolder)
            } else {
                .unknown(message)
            }
        }
    }
}

extension Job {
    /// Whether it copies the card, or a folder on it.
    func isFrom(_ mount: String) -> Bool {
        source == mount || source?.hasPrefix("\(mount)/") == true
    }
}

private extension Job {
    func isVerifiedCopy(since date: Date?) -> Bool {
        guard let date, let createdAt else {
            return false
        }

        // The daemon counts in whole seconds.
        return state == .finished && outcome == .verified && createdAt.addingTimeInterval(1) > date
    }
}

private extension [Job] {
    /// The newest offload that can go on. One that was done again since doesn't count.
    func unfinished(on mount: String) -> Job? {
        var newerSources = Set<String?>()
        for job in self {
            if newerSources.insert(job.source).inserted, job.canResume {
                return job
            }
            // The whole card includes every folder on it.
            if job.source == mount {
                return nil
            }
        }
        return nil
    }
}

/// The daemon's answer to "have you seen exactly these files before?".
enum CardRecognition: Equatable {
    case contents(files: UInt64, sameContents: [Job.ID])
    case failed(String)
}
