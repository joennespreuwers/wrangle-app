import Core

public extension MenuBarFeature {
    struct Factory: Sendable {
        private let jobStore: JobStore
        private let driveStore: DriveStore
        private let volumeAccess: VolumeAccess
        private let fileViewer: FileViewer
        private let settings: DriveSettings

        public init(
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
        }

        /// - Parameter onOpenJob: The user wants to see an offload in the app's window.
        @MainActor
        public func make(onOpenJob: @escaping (Job.ID) -> Void) -> MenuBarFeature {
            let model = MenuBarModel(
                jobStore: jobStore,
                driveStore: driveStore,
                volumeAccess: volumeAccess,
                fileViewer: fileViewer,
                settings: settings
            )
            return MenuBarFeature(model: model, item: MenuBarItem(model: model, onOpenJob: onOpenJob))
        }
    }
}
