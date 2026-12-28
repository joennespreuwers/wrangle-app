import Core
import Foundation
import Observation
import WrangleAPI

@Observable
@MainActor
final class MenuBarModel {
    var draft: ProjectDraft?
    var errorMessage: String?

    private(set) var drives = [Drive]()
    private(set) var roles: [String: DriveRole]
    private(set) var planState = PlanState.incomplete
    private(set) var existingFolders = Set<String>()
    private(set) var isBusy = false

    private var jobs = [Job]()
    private var contents = [String: CardContents]()
    private var recognitions = [String: CardRecognition]()
    private var selectedMount: String?
    /// Which folders a job copies to. The daemon only says so in the report, after the run.
    private var startedRoots = [Job.ID: [String]]()

    @ObservationIgnored private var following: Task<Void, Never>?
    @ObservationIgnored private var checks = [String: Task<Void, Never>]()
    @ObservationIgnored private var hasSeenDrives = false

    /// A card was plugged in while the app ran.
    @ObservationIgnored var onCardInserted: () -> Void = {}

    private let jobStore: JobStore
    private let driveStore: DriveStore
    private let volumeAccess: VolumeAccess
    private let fileViewer: FileViewer
    private let settings: DriveSettings

    init(
        jobStore: JobStore,
        driveStore: DriveStore,
        volumeAccess: VolumeAccess,
        fileViewer: FileViewer,
        settings: DriveSettings
    ) {
        self.jobStore = jobStore
        self.driveStore = driveStore
        self.volumeAccess = volumeAccess
        self.fileViewer = fileViewer
        self.settings = settings
        self.roles = settings.roles
    }

    enum PlanState: Equatable {
        case incomplete
        case planning
        case ready(Plan, OffloadRequest)
        case failed(String)
    }

    // MARK: - Following

    func start() {
        guard following == nil else {
            return
        }

        following = Task { [weak self, driveStore, jobStore] in
            await withDiscardingTaskGroup { group in
                group.addTask {
                    for await newDrives in await driveStore.drives() {
                        await self?.update(newDrives)
                    }
                }
                group.addTask {
                    for await newJobs in await jobStore.jobs() {
                        await self?.update(newJobs)
                    }
                }
            }
        }
    }

    func stop() {
        following?.cancel()
        following = nil
        checks.values.forEach({ $0.cancel() })
    }

    private func update(_ newDrives: [Drive]) {
        // Another card can mount at the same path. Nothing known about the old one may be left.
        let gone = drives.filter({ old in !newDrives.contains(where: { $0.isSameVolume(as: old) }) })
        for drive in gone {
            forget(drive.mount)
        }

        let added = newDrives.filter { new in
            !new.isStartupDisk && !drives.contains(where: { $0.isSameVolume(as: new) })
        }
        let isFirst = !hasSeenDrives
        drives = newDrives
        // The first list can be empty, from before the app is connected.
        hasSeenDrives = hasSeenDrives || !newDrives.isEmpty

        for drive in added {
            // One at a time would let a network drive that hangs hold up a card.
            Task {
                await inspect(drive, isNew: !isFirst)
            }
        }
    }

    private func inspect(_ drive: Drive, isNew: Bool) async {
        let found = await volumeAccess.cardContents(of: drive.mount)
        guard drives.contains(where: { $0.isSameVolume(as: drive) }) else {
            return
        }

        contents[drive.mount] = found
        guard isCard(drive) else {
            return
        }

        check(drive.mount)
        if isNew {
            if draft == nil {
                selectedMount = drive.mount
            }
            onCardInserted()
        }
    }

    private func update(_ newJobs: [Job]) {
        let ended = newJobs.filter { job in
            !job.isActive && jobs.contains(where: { $0.id == job.id && $0.isActive })
        }
        let isFirst = jobs.isEmpty && !newJobs.isEmpty
        jobs = newJobs

        for card in cards where isFirst || ended.contains(where: { $0.isFrom(card.mount) }) {
            check(card.mount)
        }
    }

    private func forget(_ mount: String) {
        if card?.mount == mount {
            selectedMount = nil
            draft = nil
        }
        checks[mount]?.cancel()
        checks[mount] = nil
        contents[mount] = nil
        recognitions[mount] = nil
    }

    // MARK: - Cards and drives

    var cards: [Drive] {
        drives.filter(isCard)
    }

    /// The card that the panel is about.
    var card: Drive? {
        cards.first(where: { $0.mount == selectedMount }) ?? cards.first
    }

    var otherDrives: [Drive] {
        drives.filter({ !$0.isStartupDisk && $0.mount != card?.mount && role(of: $0) != .ignored })
    }

    var ignoredDrives: [Drive] {
        drives.filter({ role(of: $0) == .ignored })
    }

    var workingDrive: Drive? {
        drives.first(where: { role(of: $0) == .working })
    }

    /// The working drive first.
    var destinations: [Drive] {
        let backups = drives.filter({ role(of: $0) == .backup })
        return (workingDrive.map({ [$0] }) ?? []) + backups
    }

    func contents(of drive: Drive) -> CardContents? {
        contents[drive.mount]
    }

    /// What the user said, or else what the drive looks like.
    func role(of drive: Drive) -> DriveRole? {
        if let role = roles[drive.settingsKey] {
            return role
        }

        return contents[drive.mount] != nil && !drive.isStartupDisk ? .card : nil
    }

    func setRole(_ role: DriveRole?, of drive: Drive) {
        // One drive at a time is the one to work from.
        if role == .working {
            roles = roles.filter({ $0.value != .working })
        }
        roles[drive.settingsKey] = role
        settings.roles = roles
        recheck()
    }

    func select(_ drive: Drive) {
        selectedMount = drive.mount
        draft = nil
    }

    private func isCard(_ drive: Drive) -> Bool {
        role(of: drive) == .card
    }

    // MARK: - Status

    var status: CardStatus? {
        card.map({ status(of: $0) })
    }

    func status(of card: Drive) -> CardStatus {
        CardStatus(
            mount: card.mount,
            jobs: jobs,
            recognition: recognitions[card.mount]
        )
    }

    /// Asks the daemon again about every card: files can have been added since the last time.
    func recheck() {
        for card in cards {
            check(card.mount)
        }
    }

    private func check(_ mount: String) {
        checks[mount]?.cancel()
        // An answer about what was on the card before is worth nothing now.
        recognitions[mount] = nil
        checks[mount] = Task { [weak self] in
            guard let recognition = await self?.recognize(mount), !Task.isCancelled else {
                return
            }

            self?.recognitions[mount] = recognition
        }
    }

    /// A plan writes nothing, and says which offloads had exactly the same contents.
    private func recognize(_ mount: String) async -> CardRecognition {
        guard let request = recognitionRequest(for: mount) else {
            return .failed("Choose a working drive below to check this card.")
        }

        do {
            let plan = try await jobStore.plan(request)
            if let refusal = plan.refusal {
                return .failed(refusal.message.engineMessage)
            }

            let same = plan.warnings.flatMap { warning in
                if case let .alreadyOffloaded(offloads) = warning {
                    offloads.jobs
                } else {
                    [String]()
                }
            }
            // The list of jobs doesn't have every verdict.
            for id in same.prefix(5) where jobs.contains(where: { $0.id == id && $0.verdict == nil }) {
                try? await jobStore.loadReport(id: id)
            }
            return .contents(files: plan.files, sameContents: same)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Prefers the folders of the last offload of this card: files that are there already need no space, so a drive
    /// that's nearly full doesn't get in the way.
    private func recognitionRequest(for mount: String) -> OffloadRequest? {
        let mounts = drives.filter({ !$0.isStartupDisk }).map(\.mount)
        let roots = jobs
            .first(where: { $0.source == mount && $0.report != nil })?
            .report?.destinations.map(\.root) ?? []
        if let root = roots.first(where: { root in mounts.contains(where: { root.hasPrefix("\($0)/") }) }) {
            let folder = URL(filePath: root)
            return OffloadRequest(
                source: mount,
                destinations: [.path(folder.deletingLastPathComponent().path(percentEncoded: false))],
                cardName: folder.lastPathComponent
            )
        }

        return destinations.first.map { drive in
            OffloadRequest(source: mount, destinations: [.path(drive.mount)])
        }
    }

    // MARK: - Project

    func startNewProject() {
        guard let card else {
            return
        }

        planState = .incomplete
        draft = ProjectDraft(
            place: .newProject(projectsFolder: settings.projectsFolder),
            drive: card,
            contents: contents[card.mount]
        )
    }

    func chooseFolder() async {
        guard
            let card,
            let path = await volumeAccess.chooseFolder(
                message: "Choose the project that this card belongs to.",
                startingAt: workingDrive?.mount
            )
        else {
            return
        }

        guard let drive = drive(holding: path), !isCard(drive) else {
            errorMessage = "Choose a folder on a drive that’s plugged in. For any other folder, use New Offload."
            return
        }

        if role(of: drive) != .working, role(of: drive) != .backup {
            setRole(workingDrive == nil ? .working : .backup, of: drive)
        }
        let relative = String(path.dropFirst(drive.mount.count)).pathComponents.joined(separator: "/")
        let rushes = "\(drive.mount)/\(relative)/\(ProjectDraft.rushesFolder)"
        let hasRushesFolder = await !volumeAccess.existingFolders(among: [rushes]).isEmpty
        planState = .incomplete
        draft = ProjectDraft(
            place: .folder(relative, hasRushesFolder: hasRushesFolder),
            drive: card,
            contents: contents[card.mount]
        )
    }

    /// Changes where new projects go, on every drive.
    func chooseProjectsFolder() async {
        guard
            let workingDrive,
            let path = await volumeAccess.chooseFolder(
                message: "Choose the folder on \(workingDrive.name) that new projects go in.",
                startingAt: workingDrive.mount
            )
        else {
            return
        }

        guard drive(holding: path)?.mount == workingDrive.mount else {
            errorMessage = "Choose a folder on \(workingDrive.name), the working drive."
            return
        }

        let relative = String(path.dropFirst(workingDrive.mount.count)).pathComponents.joined(separator: "/")
        settings.projectsFolder = relative
        draft?.place = .newProject(projectsFolder: relative)
    }

    var request: OffloadRequest? {
        guard let card, let draft else {
            return nil
        }

        return draft.request(source: card.mount, drives: destinations)
    }

    var canCreate: Bool {
        guard case let .ready(plan, request) = planState else {
            return false
        }

        return plan.refusal == nil && request == self.request && !isBusy
    }

    func plan() async {
        await findExistingFolders()
        guard let request else {
            planState = .incomplete
            return
        }

        planState = .planning
        do {
            // Don't scan the card for every key that's typed.
            try await Ambient.clock.sleep(for: .milliseconds(400))
            let plan = try await jobStore.plan(request)
            try Task.checkCancellation()
            planState = .ready(plan, request)
        } catch {
            guard !Task.isCancelled else {
                return
            }

            planState = .failed(error.localizedDescription)
        }
    }

    func create() async {
        guard canCreate, let draft, case let .ready(plan, request) = planState else {
            return
        }

        await run { [self] in
            let id = try await jobStore.start(request)
            startedRoots[id] = plan.roots
            self.draft = nil
            if let workingDrive {
                for folder in draft.otherFolders {
                    try await volumeAccess.createFolder(([workingDrive.mount] + folder).joined(separator: "/"))
                }
            }
        }
    }

    private func findExistingFolders() async {
        guard let draft, let mount = destinations.first?.mount else {
            existingFolders = []
            return
        }

        let found = await volumeAccess.existingFolders(among: draft.tree(on: mount).map(\.path))
        guard !Task.isCancelled else {
            return
        }

        existingFolders = found
    }

    private func drive(holding path: String) -> Drive? {
        drives.first(where: { !$0.isStartupDisk && (path == $0.mount || path.hasPrefix("\($0.mount)/")) })
    }

    // MARK: - Job

    /// The card's folder on every drive, when it's known.
    func roots(of job: Job) -> [String] {
        job.report?.destinations.map(\.root) ?? startedRoots[job.id] ?? []
    }

    /// The names of the drives that have a complete copy.
    func copies(of job: Job) -> [String] {
        let files = job.report?.files.count ?? 0
        return (job.report?.destinations ?? [])
            .filter({ $0.state == .active && $0.failedFiles == 0 && $0.verifiedFiles == files })
            .map({ drive(holding: $0.root)?.name ?? $0.root })
    }

    func reveal(_ job: Job) {
        fileViewer.reveal(roots(of: job))
    }

    func pause(_ job: Job) async {
        await run({ try await self.jobStore.pause(id: job.id) })
    }

    func resume(_ job: Job) async {
        await run({ try await self.jobStore.resume(ResumeParams(jobId: job.id)) })
    }

    func eject(_ drive: Drive) async {
        await run({ try await self.volumeAccess.eject(drive.mount) })
    }

    private func run(_ work: () async throws -> Void) async {
        guard !isBusy else {
            return
        }

        isBusy = true
        errorMessage = nil
        do {
            try await work()
        } catch {
            errorMessage = error.localizedDescription
        }
        isBusy = false
    }
}

private extension Drive {
    /// The free space can differ.
    func isSameVolume(as other: Self) -> Bool {
        mount == other.mount && uuid == other.uuid
    }
}
