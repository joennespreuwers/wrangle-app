import ClipSearch
import FolderCheck
import JobDetail
import Offload
import PresetList
import Services

public extension RootFeature.Factory {
    /// Built once, at launch.
    init(services: AppServices) {
        self.init(
            engineMonitor: services.engineMonitor,
            jobStore: services.jobStore,
            offloadFactory: OffloadFeature.Factory(
                jobStore: services.jobStore,
                driveStore: services.driveStore,
                presetStore: services.presetStore
            ),
            jobDetailFactory: JobDetailFeature.Factory(
                jobStore: services.jobStore,
                fileViewer: services.fileViewer
            ),
            folderCheckFactory: FolderCheckFeature.Factory(folderCheckStore: services.folderCheckStore),
            clipSearchFactory: ClipSearchFeature.Factory(
                clipCatalog: services.clipCatalog,
                fileViewer: services.fileViewer
            ),
            presetListFactory: PresetListFeature.Factory(
                presetStore: services.presetStore,
                driveStore: services.driveStore
            ),
            announce: services.announce
        )
    }
}
