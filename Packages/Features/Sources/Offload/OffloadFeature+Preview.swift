#if DEBUG
import Core
import Fixtures
import SwiftUI

public extension OffloadFeature.Factory {
    static func preview(
        jobStore: JobStore = MockJobStore(),
        driveStore: DriveStore = MockDriveStore(),
        presetStore: PresetStore = MockPresetStore(),
        settings: DriveSettings = MockDriveSettings()
    ) -> Self {
        Self(
            jobStore: jobStore,
            driveStore: driveStore,
            presetStore: presetStore,
            settings: settings
        )
    }
}

#Preview("Empty") {
    @Previewable @State var offload = OffloadFeature.Factory.preview().make(onStart: { _ in })

    offload.makeView()
}

#Preview("Ready") {
    @Previewable @State var offload = OffloadFeature.Factory
        .preview(jobStore: MockJobStore(plan: .withWarnings))
        .make(onStart: { _ in })

    offload.makeView()
        .onAppear(perform: offload.model.fillInExample)
}

#Preview("Refused") {
    @Previewable @State var offload = OffloadFeature.Factory
        .preview(jobStore: MockJobStore(plan: .refused))
        .make(onStart: { _ in })

    offload.makeView()
        .onAppear(perform: offload.model.fillInExample)
}

#Preview("Planning") {
    @Previewable @State var offload = OffloadFeature.Factory
        .preview(jobStore: MockJobStore(planDelay: .seconds(3_600)))
        .make(onStart: { _ in })

    offload.makeView()
        .onAppear(perform: offload.model.fillInExample)
}

private extension OffloadModel {
    func fillInExample() {
        draft.source = "/Volumes/A004"
        draft.destinations = ["/Volumes/SHUTTLE_1", "/Volumes/RAID_01"]
    }
}
#endif
