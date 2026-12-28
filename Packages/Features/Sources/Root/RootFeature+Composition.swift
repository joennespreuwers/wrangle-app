import ClipSearch
import FolderCheck
import JobDetail
import MenuBar
import Offload
import PresetList
import Services

public extension RootFeature.Factory {
    /// Built once, at launch.
    init(services: AppServices) {
        self.init(
            engineMonitor: services.engineMonitor,
            jobStore: services.jobStore,
            settings: services.driveSettings,
            offloadFactory: OffloadFeature.Factory(
                jobStore: services.jobStore,
                driveStore: services.driveStore,
                presetStore: services.presetStore,
                settings: services.driveSettings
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
            menuBarFactory: MenuBarFeature.Factory(
                jobStore: services.jobStore,
                driveStore: services.driveStore,
                volumeAccess: services.volumeAccess,
                fileViewer: services.fileViewer,
                settings: services.driveSettings
            ),
            announce: services.announce
        )
    }
}
