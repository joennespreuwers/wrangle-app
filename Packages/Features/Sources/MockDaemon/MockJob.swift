import Foundation
import WrangleAPI

public struct MockJob: Sendable {
    public var detail: JobDetail

    var requiredCopies = 2
    var mode = VerifyMode.sourceDest
    var cardName: String
    var roots: [String]
    /// What the job is told to do at its next step.
    var command: Command?

    init(
        id: String,
        source: String,
        state: JobState,
        createdUnix: Int64,
        cardName: String,
        roots: [String]
    ) {
        self.detail = JobDetail(
            jobId: id,
            source: source,
            state: state,
            createdUnix: createdUnix,
            reportsWritten: [],
            notes: []
        )
        self.cardName = cardName
        self.roots = roots
    }

    var info: JobInfo {
        JobInfo(
            jobId: detail.jobId,
            source: detail.source,
            state: detail.state,
            reason: detail.reason,
            createdUnix: detail.createdUnix,
            outcome: detail.report?.outcome,
            progress: detail.progress
        )
    }

    var card: CardSummary? {
        guard let report = detail.report else {
            return nil
        }

        return CardSummary(
            fingerprint: "mock-\(detail.jobId)",
            source: detail.source,
            jobId: detail.jobId,
            phase: "done",
            createdUnix: detail.createdUnix,
            jobs: [detail.jobId],
            safeToFormat: report.safeToFormat
        )
    }

    var hits: [CatalogueHit] {
        guard let report = detail.report else {
            return []
        }

        return report.files.map { file in
            CatalogueHit(
                jobId: detail.jobId,
                path: file.path,
                size: file.size,
                hashes: file.sourceHash.map({ ["\($0.algo.rawValue):\($0.bytes)"] }) ?? [],
                jobCreatedUnix: detail.createdUnix,
                source: detail.source,
                jobPhase: "done",
                copies: roots.map { root in
                    CatalogueCopy(
                        root: root,
                        devices: [],
                        destinationState: "active",
                        state: "verified"
                    )
                }
            )
        }
    }

    enum Command {
        case pause
        case cancel
    }

    /// A job that was done before the mock started.
    public static func finished(
        id: String,
        card: String,
        destinations: [String],
        age: TimeInterval
    ) -> Self {
        let created = Int64(Date.now.timeIntervalSince1970 - age)
        var job = Self(
            id: id,
            source: "/Volumes/\(card)",
            state: .finished,
            createdUnix: created,
            cardName: card,
            roots: destinations
        )
        job.detail.report = job.makeReport(outcome: .verified, lost: [])
        job.detail.exitCode = 0
        return job
    }

    // MARK: - Report

    static let clipSize: UInt64 = 11_800_000_000

    var clips: [String] {
        (1 ... 12).map({ "CLIPS/\(cardName)C\(String(format: "%03d", $0))_261220.MXF" })
    }

    var totalBytes: UInt64 {
        UInt64(clips.count) * Self.clipSize
    }

    /// - Parameter lost: The indexes of the destinations that dropped out.
    func makeReport(outcome: Outcome, lost: Set<Int>) -> JobReport {
        JobReport(
            jobId: detail.jobId,
            wrangleVersion: MockDaemon.version,
            source: detail.source,
            cardName: cardName,
            mode: mode,
            algos: [.xxh64],
            outcome: outcome,
            safeToFormat: makeVerdict(outcome: outcome, lost: lost),
            sourceHistories: [],
            createdUnix: detail.createdUnix,
            finishedUnix: detail.createdUnix + 840,
            tokens: [:],
            totalBytes: totalBytes,
            files: clips.enumerated().map { index, clip in
                let hash = Digest(algo: .xxh64, bytes: String(format: "%016llx", UInt64(index + 1) &* 0x9E37_79B9_7F4A))
                return FileResult(
                    path: clip,
                    size: Self.clipSize,
                    sourceHash: hash,
                    otherHashes: [],
                    destinations: roots.indices.map { index in
                        DestFile(
                            status: status(outcome: outcome, isLost: lost.contains(index)),
                            hash: hash,
                            alreadyPresent: false
                        )
                    }
                )
            },
            destinations: roots.enumerated().map { index, root in
                DestinationResult(
                    root: root,
                    state: lost.contains(index) ? .lost : .active,
                    reason: lost.contains(index) ? "Device not configured (os error 6)" : nil,
                    syncMethod: .fullFsync,
                    mhl: outcome == .verified && !lost.contains(index) ? ["ascmhl/0001_\(cardName).mhl"] : [],
                    devices: [],
                    bytesWritten: totalBytes,
                    verifiedFiles: [.verified, .partial].contains(outcome) && !lost.contains(index) ? clips.count : 0,
                    failedFiles: 0
                )
            },
            ignored: [],
            symlinks: [],
            warnings: [],
            cacheBypass: [.noCache],
            timings: Timings(copy: 510, verify: 330)
        )
    }

    private func status(outcome: Outcome, isLost: Bool) -> DestStatus {
        if isLost || outcome == .paused || outcome == .cancelled {
            .pending
        } else if outcome == .copiedUnverified {
            .copied
        } else {
            .verified
        }
    }

    private func makeVerdict(outcome: Outcome, lost: Set<Int>) -> SafeToFormat {
        let counted = outcome == .verified || outcome == .partial ? roots.count - lost.count : 0
        var reasons = [String]()
        if outcome != .verified {
            reasons.append("the job ended \(outcome.rawValue)")
        }
        for index in lost.sorted() {
            reasons
                .append("destination \(index + 1) (\(roots[index])) is unavailable: Device not configured (os error 6)")
        }
        if counted < requiredCopies {
            reasons.append("\(counted) verified copies on distinct physical devices, \(requiredCopies) needed")
        }
        return SafeToFormat(
            safe: reasons.isEmpty,
            required: requiredCopies,
            countedCopies: counted,
            reasons: reasons,
            countedOnSignOff: []
        )
    }
}
