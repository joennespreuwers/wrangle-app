import Core

public extension OffloadFeature {
    struct Factory: Sendable {
        private let jobStore: JobStore
        private let driveStore: DriveStore
        private let presetStore: PresetStore
        private let settings: DriveSettings

        public init(
            jobStore: JobStore,
            driveStore: DriveStore,
            presetStore: PresetStore,
            settings: DriveSettings
        ) {
            self.jobStore = jobStore
            self.driveStore = driveStore
            self.presetStore = presetStore
            self.settings = settings
        }

        /// - Parameter onStart: An offload has started. The form is ready for the next card.
        @MainActor
        public func make(onStart: @escaping (Job.ID) -> Void) -> OffloadFeature {
            OffloadFeature(
                model: OffloadModel(
                    jobStore: jobStore,
                    driveStore: driveStore,
                    presetStore: presetStore,
                    settings: settings,
                    onStart: onStart
                )
            )
        }
    }
}
