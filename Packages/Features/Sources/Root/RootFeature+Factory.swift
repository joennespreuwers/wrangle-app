import ClipSearch
import Core
import FolderCheck
import JobDetail
import Offload
import PresetList

public extension RootFeature {
    struct Factory: Sendable {
        private let engineMonitor: EngineMonitor
        private let jobStore: JobStore
        private let offloadFactory: OffloadFeature.Factory
        private let jobDetailFactory: JobDetailFeature.Factory
        private let folderCheckFactory: FolderCheckFeature.Factory
        private let clipSearchFactory: ClipSearchFeature.Factory
        private let presetListFactory: PresetListFeature.Factory
        private let announce: @Sendable (JobAnnouncement) async -> Void

        public init(
            engineMonitor: EngineMonitor,
            jobStore: JobStore,
            offloadFactory: OffloadFeature.Factory,
            jobDetailFactory: JobDetailFeature.Factory,
            folderCheckFactory: FolderCheckFeature.Factory,
            clipSearchFactory: ClipSearchFeature.Factory,
            presetListFactory: PresetListFeature.Factory,
            announce: @escaping @Sendable (JobAnnouncement) async -> Void
        ) {
            self.engineMonitor = engineMonitor
            self.jobStore = jobStore
            self.offloadFactory = offloadFactory
            self.jobDetailFactory = jobDetailFactory
            self.folderCheckFactory = folderCheckFactory
            self.clipSearchFactory = clipSearchFactory
            self.presetListFactory = presetListFactory
            self.announce = announce
        }

        public func make() -> RootFeature {
            RootFeature(
                model: RootModel(
                    engineMonitor: engineMonitor,
                    jobStore: jobStore,
                    offloadFactory: offloadFactory,
                    jobDetailFactory: jobDetailFactory,
                    folderCheckFactory: folderCheckFactory,
                    clipSearchFactory: clipSearchFactory,
                    presetListFactory: presetListFactory,
                    announce: announce
                )
            )
        }
    }
}
