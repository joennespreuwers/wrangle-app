import Core
import Fixtures
import Foundation
@testable import PresetList
import Testing
import WrangleAPI

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct PresetListFeatureTests {
    @Test
    func savingWithoutChangesKeepsEverything() async throws {
        let presetStore = MockPresetStore()
        let model = PresetListFeature.Factory.preview(presetStore: presetStore).make().model

        await model.edit("Feature")
        await model.save()

        #expect(model.draft == nil)
        #expect(try await presetStore.preset(named: "Feature") == .mock)
    }

    @Test
    func renamingMovesThePreset() async throws {
        let presetStore = MockPresetStore()
        let model = PresetListFeature.Factory.preview(presetStore: presetStore).make().model

        await model.edit("Feature")
        model.draft?.name = "Feature B"
        await model.save()

        #expect(try await presetStore.preset(named: "Feature B").name == "Feature B")
        await #expect(throws: EngineError.self) {
            try await presetStore.preset(named: "Feature")
        }
    }

    @Test
    func neverOverwritesAnotherPreset() async throws {
        let presetStore = MockPresetStore(presets: ["Feature": .mock, "Pickups": Preset(name: "Pickups")])
        let model = PresetListFeature.Factory.preview(presetStore: presetStore).make().model
        let follow = Task {
            await model.followPresets()
        }
        while model.presets.isEmpty {
            await Task.yield()
        }

        await model.edit("Feature")
        model.draft?.name = "Pickups"
        await model.save()

        #expect(model.draft?.problem != nil)
        #expect(try await presetStore.preset(named: "Pickups") == Preset(name: "Pickups"))
        follow.cancel()
    }

    @Test
    func aFailedSaveKeepsTheDraft() async {
        let presetStore = MockPresetStore(changeError: .notConnected)
        let model = PresetListFeature.Factory.preview(presetStore: presetStore).make().model

        await model.edit("Feature")
        await model.save()

        #expect(model.draft?.problem == "The Wrangle engine isn’t connected.")
    }

    @Test
    func namesTheDriveInsteadOfItsPath() async {
        let model = PresetListFeature.Factory.preview().make().model
        let follow = Task {
            await model.followDrives()
        }
        while model.drives.isEmpty {
            await Task.yield()
        }
        model.create()

        model.addDestination(URL(filePath: "/Volumes/SHUTTLE_1/", directoryHint: .isDirectory))
        model.addDestination(URL(filePath: "/Volumes/RAID_01/Offloads/", directoryHint: .isDirectory))
        model.addDestination(URL(filePath: "/Users/dit/Backup/", directoryHint: .isDirectory))

        #expect(
            model.draft?.preset.destinations == [
                .volume(VolumeDest(volume: "SHUTTLE_1")),
                .volume(VolumeDest(volume: "RAID_01", path: "Offloads")),
                .path("/Users/dit/Backup")
            ]
        )
        follow.cancel()
    }

    @Test(arguments: ["", "  ", "../evil", "a/b", "a.b"])
    func rejectsNamesThatCantBeAFileName(name: String) {
        var draft = PresetDraft()
        draft.name = name

        #expect(!draft.canSave)
    }
}
