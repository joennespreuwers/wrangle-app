#if DEBUG
import Core
import Fixtures
import SwiftUI

public extension FolderCheckFeature.Factory {
    static func preview(folderCheckStore: FolderCheckStore = MockFolderCheckStore()) -> Self {
        Self(folderCheckStore: folderCheckStore)
    }
}

#Preview("Checks") {
    @Previewable @State var folderCheck = FolderCheckFeature.Factory.preview().make()

    folderCheck.makeView()
}

#Preview("Empty") {
    @Previewable @State var folderCheck = FolderCheckFeature.Factory
        .preview(folderCheckStore: MockFolderCheckStore(checks: []))
        .make()

    folderCheck.makeView()
}
#endif
