import Core

public extension PresetListFeature {
    struct Factory: Sendable {
        private let presetStore: PresetStore
        private let driveStore: DriveStore

        public init(presetStore: PresetStore, driveStore: DriveStore) {
            self.presetStore = presetStore
            self.driveStore = driveStore
        }

        public func make() -> PresetListFeature {
            PresetListFeature(model: PresetListModel(presetStore: presetStore, driveStore: driveStore))
        }
    }
}
