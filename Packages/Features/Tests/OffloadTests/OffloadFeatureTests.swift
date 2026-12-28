import Core
import Fixtures
import Foundation
@testable import Offload
import Testing
import WrangleAPI

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OffloadFeatureTests {
    @Test
    func startsWhatWasPlannedAndGetsReadyForTheNextCard() async {
        let jobStore = MockJobStore()
        var startedIDs = [Job.ID]()
        let model = OffloadFeature.Factory.preview(jobStore: jobStore)
            .make(onStart: { startedIDs.append($0) })
            .model
        model.chooseSource([.card])
        model.addDestinations([.shuttle, .raid])
        model.draft.cardName = " A004 "
        model.draft.signOff = "JB"
        await model.planNow()
        #expect(model.canStart)

        await model.start()

        let request = await jobStore.startedRequests.first
        #expect(request?.source == "/Volumes/A004")
        #expect(request?.destinations == [.path("/Volumes/SHUTTLE_1"), .path("/Volumes/RAID_01")])
        #expect(request?.cardName == "A004")
        #expect(request?.unknownDevicesSignOff == "JB")
        #expect(startedIDs == ["started"])
        // The drives stay for the next card. Anything about this card goes.
        #expect(model.draft.source == nil)
        #expect(model.draft.cardName.isEmpty)
        #expect(model.draft.signOff.isEmpty)
        #expect(model.draft.destinations.count == 2)
        #expect(!model.canStart)
    }

    @Test
    func aChangeAfterThePlanNeedsANewPlan() async {
        let model = OffloadFeature.Factory.preview().make(onStart: { _ in }).model
        model.chooseSource([.card])
        model.addDestinations([.shuttle, .raid])
        await model.planNow()
        #expect(model.canStart)

        model.removeDestination("/Volumes/RAID_01")

        #expect(!model.canStart)
        await model.planNow()
        #expect(model.canStart)
    }

    @Test
    func theSettingDecidesHowManyCopiesUnlessTheUserDoes() async {
        let settings = MockDriveSettings()
        let model = OffloadFeature.Factory.preview(settings: settings).make(onStart: { _ in }).model
        model.chooseSource([.card])
        model.addDestinations([.shuttle])
        await model.planNow()
        #expect(model.request?.copies == nil)
        #expect(model.defaultCopies == 2)

        settings.isOneCopyEnough = true
        #expect(model.request?.copies == 1)
        #expect(model.defaultCopies == 1)
        // The plan was for two.
        #expect(!model.canStart)

        model.draft.copies = 2
        #expect(model.request?.copies == 2)
    }

    @Test
    func aPresetKeepsItsOwnNumberOfCopies() async {
        let model = OffloadFeature.Factory.preview(settings: MockDriveSettings(isOneCopyEnough: true))
            .make(onStart: { _ in })
            .model
        model.chooseSource([.card])
        model.draft.presetName = "Feature"
        // Not loaded yet, so nobody knows what it asks for.
        #expect(model.request != nil)
        #expect(model.request?.copies == nil)

        await model.loadPreset()

        #expect(model.preset?.copies != nil)
        #expect(model.request?.copies == nil)
    }

    @Test
    func aRefusedPlanCantStart() async {
        let jobStore = MockJobStore(plan: .refused)
        let model = OffloadFeature.Factory.preview(jobStore: jobStore).make(onStart: { _ in }).model
        model.chooseSource([.card])
        model.addDestinations([.shuttle])
        await model.planNow()

        await model.start()

        #expect(!model.canStart)
        #expect(await jobStore.startedRequests.isEmpty)
    }

    @Test
    func aFailedPlanSaysWhy() async {
        let jobStore = MockJobStore(changeError: .refused(code: -32_002, message: "bad card name"))
        let model = OffloadFeature.Factory.preview(jobStore: jobStore).make(onStart: { _ in }).model
        model.chooseSource([.card])
        model.addDestinations([.shuttle])

        await model.planNow()

        #expect(model.planState == .failed("Bad card name"))
        #expect(!model.canStart)
    }

    @Test
    func aDriveIsNeverBothCardAndDestination() {
        let model = OffloadFeature.Factory.preview().make(onStart: { _ in }).model
        model.addDestinations([.shuttle, .shuttle, .card])
        #expect(model.draft.destinations == ["/Volumes/SHUTTLE_1", "/Volumes/A004"])

        model.chooseSource([.card])
        model.addDestinations([.card])

        #expect(model.draft.destinations == ["/Volumes/SHUTTLE_1"])
    }

    @Test
    func theFreeSpaceStaysCurrentWithoutANewPlan() async {
        let driveStore = ShrinkingDriveStore()
        let model = OffloadFeature.Factory.preview(driveStore: driveStore).make(onStart: { _ in }).model
        let follow = Task {
            await model.followDrives()
        }
        while model.drives.isEmpty {
            await Task.yield()
        }
        let before = model.drives[0].available
        let planKey = model.planKey

        let refresh = Task {
            await Ambient.$clock.withValue(ImmediateClock()) {
                await model.followFreeSpace()
            }
        }
        while model.drives[0].available == before {
            await Task.yield()
        }

        #expect(model.planKey == planKey)
        refresh.cancel()
        follow.cancel()
    }

    @Test
    func optionsThatArentSetAreLeftToTheEngine() throws {
        var draft = OffloadDraft()
        #expect(draft.request == nil)
        draft.source = "/Volumes/A004"
        #expect(draft.request == nil)
        draft.presetName = "Feature"

        let request = try #require(draft.request)

        #expect(request.preset == .name("Feature"))
        #expect(request.mode == nil)
        #expect(request.hash == nil)
        #expect(request.copies == nil)
        #expect(request.existing == nil)
        #expect(request.path == nil)
        #expect(request.unknownDevicesSignOff == nil)
    }

    @Test
    func theShootDayIsTheLocalDay() throws {
        var draft = OffloadDraft()
        draft.source = "/Volumes/A004"
        draft.destinations = ["/Volumes/RAID_01"]
        // Shortly after midnight, when it can still be yesterday in Greenwich.
        let parts = DateComponents(
            year: 2_026,
            month: 12,
            day: 3,
            hour: 0,
            minute: 5
        )
        draft.shootDate = try #require(Calendar(identifier: .gregorian).date(from: parts))

        #expect(draft.request?.date == "2026-12-03")
    }
}

/// Has less free space every time it's measured.
private actor ShrinkingDriveStore: DriveStore {
    private var values = [Drive].mocks
    private var continuation: AsyncStream<[Drive]>.Continuation?

    func drives() -> AsyncStream<[Drive]> {
        let (stream, newContinuation) = AsyncStream.makeStream(of: [Drive].self, bufferingPolicy: .bufferingNewest(1))
        newContinuation.yield(values)
        continuation = newContinuation
        return stream
    }

    func refreshFreeSpace() {
        values = values.map({ $0.measured(capacity: $0.capacity, available: ($0.available ?? 0) - 1) })
        continuation?.yield(values)
    }
}

private extension OffloadModel {
    func planNow() async {
        await Ambient.$clock.withValue(ImmediateClock()) {
            await plan()
        }
    }
}

private extension URL {
    static let card = Self(filePath: "/Volumes/A004", directoryHint: .isDirectory)
    static let shuttle = Self(filePath: "/Volumes/SHUTTLE_1", directoryHint: .isDirectory)
    static let raid = Self(filePath: "/Volumes/RAID_01", directoryHint: .isDirectory)
}
