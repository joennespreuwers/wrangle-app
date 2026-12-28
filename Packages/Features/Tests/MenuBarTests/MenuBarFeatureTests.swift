import Core
import Fixtures
import Foundation
@testable import MenuBar
import Testing
import WrangleAPI

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct MenuBarFeatureTests {
    @Test
    func copiesACardToANewProjectOnBothDrives() async throws {
        let jobStore = MockJobStore(jobs: [])
        let volumeAccess = MockVolumeAccess()
        let model = try await makeModel(jobStore: jobStore, volumeAccess: volumeAccess)
        #expect(model.card?.name == "A004")
        #expect(model.destinations.map(\.name) == ["SHUTTLE_1", "RAID_01"])

        model.startNewProject()
        #expect(model.draft?.label == "FX3")
        await model.planNow()
        #expect(!model.canCreate)
        model.draft?.project = "Launch"
        await model.planNow()
        #expect(model.canCreate)
        model.draft?.client = "WKDAY"
        // The plan was for other folders.
        #expect(!model.canCreate)
        await model.planNow()
        await model.create()

        let request = await jobStore.startedRequests.first
        #expect(request?.source == "/Volumes/A004")
        #expect(request?.destinations.count == 2)
        #expect(model.draft == nil)
        let created = await volumeAccess.createdFolders
        #expect(created.compactMap({ $0.split(separator: "/").last }) == ["audio", "assets", "project", "export"])
        #expect(created.first?.hasPrefix("/Volumes/SHUTTLE_1/WKDAY/") == true)
        #expect(created.first?.hasSuffix(" Launch/audio") == true)
        model.stop()
    }

    @Test
    func asksForOneCopyWhenThatsEnough() async throws {
        let settings = MockDriveSettings()
        let model = try await makeModel(settings: settings)
        model.startNewProject()
        model.draft?.project = "Launch"
        #expect(model.request != nil)
        #expect(model.request?.copies == nil)

        settings.isOneCopyEnough = true

        #expect(model.request?.copies == 1)
        model.stop()
    }

    @Test
    func theProjectStaysOpenForTheNextCard() async throws {
        let jobStore = MockJobStore(jobs: [])
        let settings = MockDriveSettings()
        let model = try await makeModel(jobStore: jobStore, settings: settings)
        #expect(model.project == nil)
        model.startNewProject()
        model.draft?.project = "Launch"
        await model.planNow()
        await model.create()

        #expect(model.project?.name.hasSuffix(" Launch") == true)
        #expect(settings.projects.first?.jobIDs == ["started"])

        model.addToProject()
        #expect(model.draft?.isNewProject == false)
        await model.planNow()
        await model.create()

        let requests = await jobStore.startedRequests
        #expect(requests.count == 2)
        #expect(requests.first?.path == requests.last?.path)
        #expect(settings.projects.count == 1)
        model.stop()
    }

    @Test
    func anotherCardWithTheSameNameGetsANumber() async throws {
        var plan = Plan.mock
        plan.refusal = Refusal(kind: "merge_conflict", message: "it holds another card")
        let jobStore = MockJobStore(jobs: [], plan: plan)
        let model = try await makeModel(
            jobStore: jobStore,
            settings: MockDriveSettings(projects: [Project(folder: "Launch")])
        )
        model.addToProject()
        #expect(model.request?.existing == nil)

        await model.planNow()
        #expect(model.request?.existing == .suffix)
        #expect(!model.canCreate)

        // Refused again: that's for the user to see, not to try forever.
        await model.planNow()
        #expect(model.planState == .ready(plan, try #require(model.request)))
        #expect(!model.canCreate)
        model.stop()
    }

    @Test
    func aCardThatWasFilledAgainIsLookedAtAsANewCard() async throws {
        var plan = Plan.mock
        plan.refusal = Refusal(kind: "merge_conflict", message: "it holds another card")
        let jobStore = MockJobStore(jobs: [], plan: plan)
        let model = try await makeModel(jobStore: jobStore)
        try await waitUntil({ model.status != .checking })

        #expect(await jobStore.plannedRequests.map(\.existing) == [nil, .suffix])
        model.stop()
    }

    @Test
    func aRefusedPlanCantStart() async throws {
        let jobStore = MockJobStore(jobs: [], plan: .refused)
        let model = try await makeModel(jobStore: jobStore)
        model.startNewProject()
        model.draft?.project = "Launch"
        await model.planNow()

        await model.create()

        #expect(!model.canCreate)
        #expect(await jobStore.startedRequests.isEmpty)
        model.stop()
    }

    @Test
    func withoutAWorkingDriveNothingIsClaimed() async throws {
        let model = try await makeModel(settings: MockDriveSettings(roles: [:]))
        try await waitUntil({ model.status != .checking })

        #expect(model.status == .unknown("Choose a working drive below to check this card."))
        model.stop()
    }

    @Test
    func onlyOneDriveIsTheWorkingDrive() async throws {
        let settings = MockDriveSettings()
        let model = try await makeModel(settings: settings)
        let raid = try #require(model.drives.first(where: { $0.name == "RAID_01" }))

        model.setRole(.working, of: raid)

        #expect(model.destinations.map(\.name) == ["RAID_01"])
        #expect(settings.roles == ["BBBB-2222": .working])
        model.stop()
    }

    @Test
    func aCardThatIsSwappedAtTheSamePathIsCheckedAgain() async throws {
        let driveStore = SwappingDriveStore()
        let model = try await makeModel(driveStore: driveStore)
        var insertions = 0
        model.onCardInserted = { insertions += 1 }
        model.startNewProject()

        await driveStore.swapCard()
        try await waitUntil({ insertions > 0 })

        #expect(model.card?.uuid == "NEW-CARD")
        // The draft was about the card that's gone.
        #expect(model.draft == nil)
        model.stop()
    }

    private func makeModel(
        jobStore: MockJobStore = MockJobStore(jobs: []),
        driveStore: DriveStore = MockDriveStore(),
        volumeAccess: MockVolumeAccess = MockVolumeAccess(),
        settings: MockDriveSettings = MockDriveSettings()
    ) async throws -> MenuBarModel {
        let model = MenuBarFeature.Factory
            .preview(
                jobStore: jobStore,
                driveStore: driveStore,
                volumeAccess: volumeAccess,
                settings: settings
            )
            .make(onOpenJob: { _ in })
            .model
        model.start()
        try await waitUntil({ model.card != nil })
        return model
    }
}

private struct TimedOut: Error {}

/// Fails after a while, instead of waiting forever.
@MainActor
private func waitUntil(_ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(5)
    while !condition() {
        guard ContinuousClock.now < deadline else {
            throw TimedOut()
        }

        try await Task.sleep(for: .milliseconds(5))
    }
}

/// Puts another card in the reader, between two looks at the drives.
private actor SwappingDriveStore: DriveStore {
    private var continuation: AsyncStream<[Drive]>.Continuation?

    func drives() -> AsyncStream<[Drive]> {
        let (stream, newContinuation) = AsyncStream.makeStream(of: [Drive].self)
        newContinuation.yield(.mocks)
        continuation = newContinuation
        return stream
    }

    func refreshFreeSpace() {}

    func swapCard() {
        var drives = [Drive].mocks
        drives[1] = Drive(volume: Volume(
            mount: "/Volumes/A004",
            label: "A004",
            uuid: "NEW-CARD",
            fs: .exfat
        ))
        continuation?.yield(drives)
    }
}

private extension MenuBarModel {
    func planNow() async {
        await Ambient.$clock.withValue(ImmediateClock()) {
            await plan()
        }
    }
}
