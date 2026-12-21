#if DEBUG
import Core
import Fixtures
import SwiftUI

public extension PresetListFeature.Factory {
    static func preview(
        presetStore: PresetStore = MockPresetStore(),
        driveStore: DriveStore = MockDriveStore()
    ) -> Self {
        Self(presetStore: presetStore, driveStore: driveStore)
    }
}

#Preview("Presets") {
    @Previewable @State var presetList = PresetListFeature.Factory.preview().make()

    presetList.makeView()
}

#Preview("Empty") {
    @Previewable @State var presetList = PresetListFeature.Factory
        .preview(presetStore: MockPresetStore(presets: [:]))
        .make()

    presetList.makeView()
}

#Preview("Editor") {
    @Previewable @State var presetList = PresetListFeature.Factory.preview().make()

    presetList.makeView()
        .task {
            await presetList.model.edit("Feature")
        }
}
#endif
