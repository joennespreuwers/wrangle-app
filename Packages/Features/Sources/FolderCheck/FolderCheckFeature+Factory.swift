import Core

public extension FolderCheckFeature {
    struct Factory: Sendable {
        private let folderCheckStore: FolderCheckStore

        public init(folderCheckStore: FolderCheckStore) {
            self.folderCheckStore = folderCheckStore
        }

        public func make() -> FolderCheckFeature {
            FolderCheckFeature(model: FolderCheckModel(folderCheckStore: folderCheckStore))
        }
    }
}
