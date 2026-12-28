import Foundation
import WrangleAPI

/// One offload, as far as the daemon has told us about it.
///
/// Every claim comes from the daemon. In particular, the app never decides by itself that a card is safe to format: see
/// ``isSafeToFormat``.
public struct Job: Identifiable, Equatable, Sendable {
    public let id: String

    public private(set) var source: String?
    public private(set) var cardName: String?
    public private(set) var state = JobState.preparing
    public private(set) var reason: String?
    public private(set) var createdAt: Date?
    public private(set) var stage: Stage?
    public private(set) var progress: JobProgress?
    public private(set) var scan: JobScan?
    public private(set) var refusal: Refusal?
    public private(set) var outcome: Outcome?
    public private(set) var verdict: SafeToFormat?
    public private(set) var warnings = [Warning]()
    public private(set) var issues = [JobIssue]()
    public private(set) var report: JobReport?
    public private(set) var reportsWritten = [ReportWritten]()
    public private(set) var notes = [String]()

    public init(id: String) {
        self.id = id
    }

    // MARK: - Derived facts

    /// What the card is called: its name on the destinations, else the source folder's name.
    public var title: String {
        if let cardName, !cardName.isEmpty {
            return cardName
        }

        guard let source else {
            return id
        }

        return URL(filePath: source).lastPathComponent
    }

    /// True while the daemon works on the job.
    public var isActive: Bool {
        switch state {
        case .preparing, .running, .pausing:
            true

        case .cancelled, .paused, .refused, .finished, .error, .unrecognized:
            false
        }
    }

    /// Only true when the daemon gave that verdict for a run that ended, and the job hasn't been resumed since.
    ///
    /// Never for a folder on a card. The daemon's verdict is about what it was given, not about the rest of the card.
    public var isSafeToFormat: Bool {
        state == .finished && verdict?.safe == true && !isFolderOnVolume
    }

    /// A folder on a card has all the verified copies it needs. That says nothing about the rest of the card.
    public var isFolderCopied: Bool {
        state == .finished && verdict?.safe == true && isFolderOnVolume
    }

    private var isFolderOnVolume: Bool {
        let folders = (source ?? "").split(separator: "/")
        return folders.first == "Volumes" && folders.count > 2
    }

    public var canPause: Bool {
        state == .running || state == .preparing
    }

    /// Paused jobs, and finished ones with something left to do.
    public var canResume: Bool {
        switch state {
        case .paused, .error:
            true

        case .finished:
            outcome == .partial || outcome == .failed || outcome == .paused

        case .preparing, .running, .pausing, .refused, .cancelled, .unrecognized:
            false
        }
    }

    public var canCancel: Bool {
        isActive && state != .pausing || state == .paused
    }

    // MARK: - Updates

    /// The daemon only reports the name that the user gave a card once its report is there. Two cards that both mount
    /// as
    /// "Untitled" have to be told apart before that.
    public mutating func identify(with request: OffloadRequest) {
        source = request.source
        cardName = request.cardName
    }

    /// Takes only what the events leave out. The rest of the info can be older than the events already applied.
    public mutating func identify(with info: JobInfo) {
        source = info.source
        createdAt = Date(timeIntervalSince1970: TimeInterval(info.createdUnix))
    }

    public mutating func update(with info: JobInfo) {
        source = info.source
        reason = info.reason
        createdAt = Date(timeIntervalSince1970: TimeInterval(info.createdUnix))
        enter(info.state)
        outcome = info.outcome
        progress = info.progress
        stage = info.progress?.stage ?? stage
    }

    public mutating func update(with detail: JobDetail) {
        source = detail.source
        reason = detail.reason
        createdAt = Date(timeIntervalSince1970: TimeInterval(detail.createdUnix))
        enter(detail.state)
        progress = detail.progress
        stage = detail.progress?.stage ?? stage
        refusal = detail.refusal
        reportsWritten = detail.reportsWritten
        notes = detail.notes
        report = detail.report

        guard let newReport = detail.report else {
            return
        }

        cardName = newReport.cardName ?? cardName
        warnings = newReport.warnings

        // While a resumed job runs, its report is still the one of the run before.
        if !isActive {
            outcome = newReport.outcome
            verdict = newReport.safeToFormat
        }
    }

    /// The card list has the verdict of a card's latest job, which the job list lacks.
    public mutating func update(with card: CardSummary) {
        guard card.jobId == id, !isActive else {
            return
        }

        verdict = card.safeToFormat
    }

    // One case per event.
    // swiftlint:disable:next cyclomatic_complexity
    public mutating func apply(_ event: Event) {
        switch event {
        case let .jobState(change):
            reason = change.reason
            refusal = change.refusal
            enter(change.state)

        case let .jobStage(change):
            stage = change.stage
            progress = nil

        case let .jobScanned(scanned):
            scan = JobScan(
                files: scanned.files,
                bytes: scanned.bytes,
                ignored: scanned.ignored
            )

        case let .jobProgress(change):
            stage = change.progress.stage
            progress = change.progress

        case let .preflightWarning(change):
            if !warnings.contains(change.warning) {
                warnings.append(change.warning)
            }

        case let .cardSafe(change):
            verdict = change.verdict

        case let .cardNotSafe(change):
            verdict = change.verdict

        case let .jobFinished(change):
            enter(change.state)
            outcome = change.outcome
            progress = nil

        case .jobRetry, .fileFailed, .destinationUnavailable:
            if let issue = JobIssue(event), !issues.contains(issue) {
                issues.append(issue)
            }

        case .volumeMounted, .volumeUnmounted, .verifyProgress, .verifyDone, .unrecognized:
            break
        }
    }

    private mutating func enter(_ newState: JobState) {
        let wasActive = isActive
        state = newState

        // An earlier verdict says nothing about a run that's still going.
        if isActive {
            verdict = nil
            outcome = nil
        }

        // The run that starts reports its own problems.
        if isActive, !wasActive {
            issues = []
            warnings = []
        }
    }
}
