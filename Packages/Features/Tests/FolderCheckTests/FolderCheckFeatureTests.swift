import Core
import Fixtures
@testable import FolderCheck
import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FolderCheckFeatureTests {
    @Test
    func startsACheckForEveryFolder() async {
        let folderCheckStore = MockFolderCheckStore(checks: [])
        let model = FolderCheckFeature.Factory.preview(folderCheckStore: folderCheckStore).make().model
        let follow = Task {
            await model.follow()
        }

        await model.start([URL(filePath: "/Volumes/RAID_01/A001"), URL(filePath: "/Volumes/RAID_01/A002")])
        while model.checks.count < 2 {
            await Task.yield()
        }

        #expect(model.checks.map(\.path) == ["/Volumes/RAID_01/A002", "/Volumes/RAID_01/A001"])
        await model.cancel(model.checks[0])
        #expect(await folderCheckStore.cancelledIDs == [model.checks[0].id])
        follow.cancel()
    }

    @Test
    func showsWhyACheckDidntStart() async {
        let folderCheckStore = MockFolderCheckStore(changeError: .notConnected)
        let model = FolderCheckFeature.Factory.preview(folderCheckStore: folderCheckStore).make().model

        await model.start([URL(filePath: "/Volumes/RAID_01/A001")])

        #expect(model.errorMessage == "The Wrangle engine isn’t connected.")
    }
}
