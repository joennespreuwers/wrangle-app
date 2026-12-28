import Core
import Foundation
import Observation
import WrangleAPI

/// Copies a project from the working drive to the backup drives, one folder at a time.
///
/// Every folder is an offload of its own, so the daemon verifies it, and checks a card against the MHL history that was
/// made when it was copied.
@Observable
@MainActor
final class ProjectBackup {
    private(set) var state = State.unknown
    /// Why folders weren't backed up.
    private(set) var problems = [String]()
    /// Files that aren't in any folder of the backup.
    private(set) var looseFiles = 0
    private(set) var isRunning = false
    private(set) var isStopping = false

    private let jobStore: JobStore
    private let volumeAccess: VolumeAccess

    init(jobStore: JobStore, volumeAccess: VolumeAccess) {
        self.jobStore = jobStore
        self.volumeAccess = volumeAccess
    }

    enum State: Equatable {
        case unknown
        /// The project's folder isn't on the working drive.
        case notFound
        case checked(missing: [String], total: Int)
        case running(folder: String, number: Int, total: Int)
    }

    /// Where a project is, and where it has to go.
    struct Route: Equatable {
        let project: Project
        let working: Drive
        let backups: [Drive]

        var folder: String {
            "\(working.mount)/\(project.folder)"
        }

        static func == (lhs: Self, rhs: Self) -> Bool {
            // The free space can differ.
            lhs.project.folder == rhs.project.folder && lhs.working.mount == rhs.working.mount
                && lhs.backups.map(\.mount) == rhs.backups.map(\.mount)
        }
    }

    // MARK: - Checking

    func forget() {
        guard !isRunning else {
            return
        }

        state = .unknown
        problems = []
        looseFiles = 0
    }

    /// Compares what's in the project now with what the daemon verified on the backup drives.
    func check(_ route: Route) async {
        guard !isRunning else {
            return
        }

        let newState = await look(at: route)
        guard !Task.isCancelled, !isRunning else {
            return
        }

        state = newState
    }

    private func look(at route: Route) async -> State {
        guard let files = await volumeAccess.files(in: route.folder) else {
            return .notFound
        }

        looseFiles = files.looseFiles.count
        let folders = files.backupFolders
        await loadReports(route)
        let jobs = await jobStore.currentJobs()
        var missing = [String]()
        for folder in folders where await !isBackedUp(folder, files.subfolder(folder), route, jobs) {
            missing.append(folder)
        }
        return .checked(missing: missing, total: folders.count)
    }

    private func isBackedUp(
        _ folder: String,
        _ files: FolderFiles,
        _ route: Route,
        _ jobs: [Job]
    ) async -> Bool {
        let mounts = route.backups.map(\.mount)
        guard !mounts.isEmpty else {
            return false
        }

        for job in jobs {
            guard let copies = job.verifiedCopies(of: files, in: "\(route.folder)/\(folder)", on: mounts) else {
                continue
            }

            // It was verified then. It has to be there still.
            var isThere = true
            for copy in copies where isThere {
                isThere = await volumeAccess.files(in: copy)?.media == files.media
            }
            if isThere {
                return true
            }
        }
        return false
    }

    /// The list of jobs doesn't say what they copied, or where to.
    private func loadReports(_ route: Route) async {
        for job in await jobStore.currentJobs() where job.state == .finished && job.report == nil {
            guard !Task.isCancelled else {
                return
            }

            try? await jobStore.loadReport(id: job.id)
        }
    }

    // MARK: - Copying

    /// Copies what's missing. Nothing that's on a backup drive already is changed.
    ///
    /// - Parameter onStart: Another folder's offload has started.
    func run(_ route: Route, onStart: (Job.ID) -> Void) async {
        guard !isRunning, !route.backups.isEmpty else {
            return
        }

        isRunning = true
        isStopping = false
        problems = []
        state = .unknown
        let found = await look(at: route)
        var missing = [String]()
        if case let .checked(folders, _) = found {
            missing = folders
        }

        for (index, folder) in missing.enumerated() where !isStopping {
            state = .running(
                folder: folder,
                number: index + 1,
                total: missing.count
            )
            do {
                if let problem = try await copy(folder, route, onStart) {
                    problems.append("\(folder): \(problem)")
                }
            } catch {
                problems.append("\(folder): \(error.localizedDescription)")
                break
            }
        }

        state = await look(at: route)
        isRunning = false
        isStopping = false
    }

    /// After the folder that's being copied.
    func stop() {
        isStopping = true
    }

    /// - Returns: What went wrong, or `nil` when the daemon verified it on every backup drive.
    private func copy(
        _ folder: String,
        _ route: Route,
        _ onStart: (Job.ID) -> Void
    ) async throws -> String? {
        var request = Self.request(for: folder, route)
        var plan = try await jobStore.plan(request)
        // Something changed since the last backup. The older version stays, so this one goes next to it.
        if plan.refusal?.kind == "merge_conflict" {
            request.existing = .suffix
            plan = try await jobStore.plan(request)
        }
        if let refusal = plan.refusal {
            return refusal.message.engineMessage
        }

        let id = try await jobStore.start(request)
        onStart(id)
        guard let job = await end(of: id) else {
            return "The offload was lost. Try again."
        }

        if job.state == .paused || job.state == .cancelled {
            isStopping = true
        }
        return job.state == .finished && job.verdict?.safe == true ? nil : job.problem
    }

    static func request(for folder: String, _ route: Route) -> OffloadRequest {
        let folders = "\(route.project.folder)/\(folder)".pathComponents
        return OffloadRequest(
            source: "\(route.folder)/\(folder)",
            destinations: route.backups.map({ .path($0.mount) }),
            cardName: folders.last,
            path: folders.dropLast().joined(separator: "/"),
            // The one on the working drive isn't counted: that's the source.
            copies: UInt32(route.backups.count)
        )
    }

    private func end(of id: Job.ID) async -> Job? {
        for await jobs in await jobStore.jobs() {
            guard let job = jobs.first(where: { $0.id == id }), !job.isActive else {
                continue
            }

            if job.state == .finished, job.verdict == nil || job.report == nil {
                try? await jobStore.loadReport(id: id)
                return await jobStore.currentJobs().first(where: { $0.id == id })
            }
            return job
        }
        return nil
    }
}

private extension Job {
    var problem: String {
        switch state {
        case .paused:
            "It’s paused. Resume it, or start the backup again later."

        case .cancelled:
            "It was cancelled."

        default:
            (refusal?.message ?? verdict?.reasons.first ?? reason)?.engineMessage ?? "It wasn’t verified."
        }
    }
}
