import ClipSearch
import Core
import FolderCheck
import JobDetail
import MenuBar
import Observation
import Offload
import PresetList
import WrangleAPI

@Observable
@MainActor
final class RootModel {
    var selection: SidebarItem? = .offload {
        didSet {
            openSelectedJob()
        }
    }

    private(set) var engineState = EngineState.connecting
    private(set) var jobs = [Job]()
    /// The job that's selected in the sidebar.
    private(set) var jobDetail: JobDetailFeature?

    @ObservationIgnored private(set) lazy var offload: OffloadFeature = offloadFactory.make(
        onStart: { [weak self] id in
            self?.selection = .job(id)
        }
    )

    @ObservationIgnored private(set) lazy var clipSearch: ClipSearchFeature = clipSearchFactory.make(
        onOpenJob: { [weak self] id in
            self?.selection = .job(id)
        }
    )

    @ObservationIgnored private(set) lazy var menuBar: MenuBarFeature = menuBarFactory.make(
        onOpenJob: { [weak self] id in
            self?.selection = .job(id)
        }
    )

    let folderCheck: FolderCheckFeature
    let presetList: PresetListFeature

    @ObservationIgnored private var following: Task<Void, Never>?

    private let engineMonitor: EngineMonitor
    private let jobStore: JobStore
    let settings: DriveSettings
    private let offloadFactory: OffloadFeature.Factory
    private let jobDetailFactory: JobDetailFeature.Factory
    private let clipSearchFactory: ClipSearchFeature.Factory
    private let menuBarFactory: MenuBarFeature.Factory
    private let announce: @Sendable (JobAnnouncement) async -> Void

    nonisolated init(
        engineMonitor: EngineMonitor,
        jobStore: JobStore,
        settings: DriveSettings,
        offloadFactory: OffloadFeature.Factory,
        jobDetailFactory: JobDetailFeature.Factory,
        folderCheckFactory: FolderCheckFeature.Factory,
        clipSearchFactory: ClipSearchFeature.Factory,
        presetListFactory: PresetListFeature.Factory,
        menuBarFactory: MenuBarFeature.Factory,
        announce: @escaping @Sendable (JobAnnouncement) async -> Void
    ) {
        self.engineMonitor = engineMonitor
        self.jobStore = jobStore
        self.settings = settings
        self.offloadFactory = offloadFactory
        self.jobDetailFactory = jobDetailFactory
        self.folderCheck = folderCheckFactory.make()
        self.clipSearchFactory = clipSearchFactory
        self.presetList = presetListFactory.make()
        self.menuBarFactory = menuBarFactory
        self.announce = announce
    }

    /// Follows the engine and its jobs for as long as the app runs, also when its window is closed: that's when a
    /// notification matters the most.
    func start() {
        guard following == nil else {
            return
        }

        following = Task { [weak self, engineMonitor, jobStore] in
            await withDiscardingTaskGroup { group in
                group.addTask {
                    for await newState in await engineMonitor.engineStates() {
                        await self?.update(newState)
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

    func reconnect() async {
        await engineMonitor.reconnect()
    }

    private func update(_ newState: EngineState) {
        engineState = newState
    }

    private func update(_ newJobs: [Job]) {
        let announcements = newJobs.compactMap { newJob in
            jobs.first(where: { $0.id == newJob.id }).flatMap({ JobAnnouncement(from: $0, to: newJob) })
        }
        jobs = newJobs

        for announcement in announcements {
            // The first one waits for the user to allow notifications. The list doesn't.
            Task { [announce] in
                await announce(announcement)
            }
        }
    }

    private func openSelectedJob() {
        guard case let .job(id) = selection else {
            jobDetail = nil
            return
        }

        jobDetail = jobDetailFactory.make(jobID: id)
    }
}
