#if DEBUG
import Core
import Foundation
import WrangleAPI

// MARK: - Jobs

public extension Job {
    /// Two verified copies.
    static let safe = finished(
        id: "safe",
        card: "A003",
        verdict: .passed,
        outcome: .verified
    )

    /// One of the drives was unplugged.
    static let partial = finished(
        id: "partial",
        card: "B002",
        verdict: .failed,
        outcome: .partial,
        lost: 1
    )

    static let running: Self = {
        var job = Self(id: "running")
        job.update(
            with: JobInfo(
                jobId: "running",
                source: "/Volumes/A004",
                state: .running,
                createdUnix: 1_797_860_000,
                progress: Progress(
                    stage: .copy,
                    doneBytes: 61_000_000_000,
                    totalBytes: 141_600_000_000,
                    bytesPerSec: 742_000_000,
                    etaSecs: 108
                )
            )
        )
        return job
    }()

    static let paused: Self = {
        var job = Self.running
        job.apply(.jobState(EventJobState(
            jobId: "running",
            state: .paused,
            reason: "paused by the user"
        )))
        return job
    }()

    private static func finished(
        id: String,
        card: String,
        verdict: SafeToFormat,
        outcome: Outcome,
        lost: Int? = nil
    ) -> Self {
        let report = JobReport.mock(
            id: id,
            card: card,
            verdict: verdict,
            outcome: outcome,
            lost: lost
        )
        var job = Self(id: id)
        job.update(
            with: JobDetail(
                jobId: id,
                source: "/Volumes/\(card)",
                state: .finished,
                createdUnix: report.createdUnix,
                report: report,
                reportsWritten: [ReportWritten(path: "/Volumes/RAID_01/_reports/\(card).txt")],
                notes: []
            )
        )
        return job
    }
}

public extension SafeToFormat {
    static let passed = Self(
        safe: true,
        required: 2,
        countedCopies: 2,
        reasons: [],
        countedOnSignOff: []
    )

    static let failed = Self(
        safe: false,
        required: 2,
        countedCopies: 1,
        reasons: [
            "destination 2 (/Volumes/RAID_01/B002) is unavailable: Device not configured (os error 6)",
            "1 verified copies on distinct physical devices, 2 needed"
        ],
        countedOnSignOff: []
    )
}

private extension JobReport {
    static func mock(
        id: String,
        card: String,
        verdict: SafeToFormat,
        outcome: Outcome,
        lost: Int?
    ) -> Self {
        let clips = (1 ... 12).map({ "CLIPS/\(card)C\(String(format: "%03d", $0))_261220.MXF" })
        let hash = Digest(algo: .xxh64, bytes: "6b6c743e3a3ac877")
        return Self(
            jobId: id,
            wrangleVersion: "0.3.3",
            source: "/Volumes/\(card)",
            cardName: card,
            mode: .sourceDest,
            algos: [.xxh64],
            outcome: outcome,
            safeToFormat: verdict,
            sourceHistories: [],
            createdUnix: 1_797_800_000,
            finishedUnix: 1_797_800_840,
            tokens: [:],
            totalBytes: 141_600_000_000,
            files: clips.map { clip in
                FileResult(
                    path: clip,
                    size: 11_800_000_000,
                    sourceHash: hash,
                    otherHashes: [],
                    destinations: (0 ..< 2).map { index in
                        DestFile(
                            status: index == lost ? .pending : .verified,
                            hash: hash,
                            alreadyPresent: false
                        )
                    }
                )
            },
            destinations: ["SHUTTLE_1", "RAID_01"].enumerated().map { index, drive in
                DestinationResult(
                    root: "/Volumes/\(drive)/\(card)",
                    state: index == lost ? .lost : .active,
                    reason: index == lost ? "Device not configured (os error 6)" : nil,
                    syncMethod: .fullFsync,
                    mhl: index == lost ? [] : ["ascmhl/0001_\(card).mhl"],
                    devices: [],
                    bytesWritten: 141_600_000_000,
                    verifiedFiles: index == lost ? 0 : 12,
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
}

// MARK: - Plans

public extension Plan {
    static let mock = Self(
        source: "/Volumes/A004",
        roots: ["/Volumes/SHUTTLE_1/A004", "/Volumes/RAID_01/A004"],
        files: 212,
        bytes: 412_000_000_000,
        mode: .sourceDest,
        algos: [.xxh64],
        copies: 2,
        tokens: [:],
        reports: [.txt, .csv, .json],
        warnings: [],
        notes: []
    )

    static let refused: Self = {
        var plan = mock
        plan.refusal = Refusal(kind: "no_space", message: "/Volumes/SHUTTLE_1 has 12 GB free, 412 GB needed")
        return plan
    }()

    static let withWarnings: Self = {
        var plan = mock
        plan.warnings = [
            .merging(WarningMerging(root: "/Volumes/SHUTTLE_1/A004", existingFiles: 40)),
            .zeroByteFiles(WarningZeroByteFiles(count: 1))
        ]
        return plan
    }()
}

// MARK: - Drives

public extension [Drive] {
    static let mocks = [
        Drive(volume: Volume(
            mount: "/",
            label: "Macintosh HD",
            fs: .apfs
        )),
        Drive(
            volume: Volume(
                mount: "/Volumes/A004",
                label: "A004",
                uuid: "5C1D-9A02",
                fs: .exfat
            ),
            capacity: 512_000_000_000,
            available: 100_000_000_000
        ),
        Drive(
            volume: Volume(
                mount: "/Volumes/SHUTTLE_1",
                label: "SHUTTLE_1",
                uuid: "AAAA-1111",
                fs: .exfat
            ),
            capacity: 4_000_000_000_000,
            available: 2_300_000_000_000
        ),
        Drive(
            volume: Volume(
                mount: "/Volumes/RAID_01",
                label: "RAID_01",
                uuid: "BBBB-2222",
                fs: .apfs
            ),
            capacity: 24_000_000_000_000,
            available: 11_000_000_000_000
        )
    ]
}

// MARK: - Presets

public extension Preset {
    static let mock = Self(
        name: "Feature",
        color: "#e8590c",
        path: "{production}/{date:%Y%m%d}/{shootday:02}/{camera}",
        destinations: [
            .volume(VolumeDest(volume: "SHUTTLE_1")),
            .path("/Volumes/RAID_01/Offloads")
        ],
        mode: "source+dest",
        hash: ["xxh64", "md5"],
        copies: 2,
        cardPattern: #"^[A-Z][0-9]+$"#,
        tokens: ["production": "Nightshoot", "shootday": "3"],
        cameraRules: [CameraRule(pattern: #"^A[0-9]+"#, camera: "A")]
    )
}

// MARK: - Checks

public extension [VerifyTask] {
    static let mocks = [
        VerifyTask(
            taskId: "running",
            path: "/Volumes/RAID_01/A004",
            state: .running,
            filesDone: 48
        ),
        VerifyTask(
            taskId: "mismatch",
            path: "/Volumes/SHUTTLE_1/B002",
            state: .mismatch,
            filesDone: 12,
            result: .problems
        ),
        VerifyTask(
            taskId: "ok",
            path: "/Volumes/RAID_01/A003",
            state: .ok,
            filesDone: 12,
            result: .passed
        )
    ]
}

private extension VerifyResult {
    static let passed = Self(
        ok: true,
        verified: 12,
        missing: [],
        newFiles: [],
        sizeMismatches: [],
        hashMismatches: [],
        unverifiable: [],
        readErrors: [],
        chainIssues: [],
        referenceIssues: [],
        report: ""
    )

    static let problems: Self = {
        var result = passed
        result.ok = false
        result.verified = 10
        result.missing = ["CLIPS/B002C011.MXF"]
        result.hashMismatches = [
            HashMismatch(
                path: "CLIPS/B002C004.MXF",
                format: "xxh64",
                expected: "6b6c743e",
                actual: "0093bfe1"
            )
        ]
        return result
    }()
}

// MARK: - Clips

public extension [CatalogueHit] {
    static let mocks = (1 ... 3).map { number in
        CatalogueHit(
            jobId: "safe",
            path: "CLIPS/A003C00\(number)_261220.MXF",
            size: 11_800_000_000,
            hashes: ["xxh64:6b6c743e3a3ac877"],
            jobCreatedUnix: 1_797_800_000,
            source: "/Volumes/A003",
            jobPhase: "done",
            copies: ["SHUTTLE_1", "RAID_01"].map { drive in
                CatalogueCopy(
                    root: "/Volumes/\(drive)/A003",
                    devices: [],
                    destinationState: "active",
                    state: "verified"
                )
            }
        )
    }
}
#endif
