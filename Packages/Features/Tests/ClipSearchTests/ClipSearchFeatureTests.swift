@testable import ClipSearch
import Core
import Fixtures
import Testing

@MainActor
struct ClipSearchFeatureTests {
    @Test
    func findsClipsAndOpensTheirOffload() async throws {
        var openedIDs = [Job.ID]()
        let model = ClipSearchFeature.Factory.preview().make(onOpenJob: { openedIDs.append($0) }).model
        model.query = " c002 "

        await model.searchNow()

        guard case let .found(hits) = model.phase else {
            Issue.record("Found nothing: \(model.phase)")
            return
        }

        #expect(hits.map(\.clip.path) == ["CLIPS/A003C002_261220.MXF"])
        try model.openJob(of: #require(hits.first))
        #expect(openedIDs == ["safe"])
    }

    @Test
    func anEmptyQueryClearsTheResults() async {
        let model = ClipSearchFeature.Factory.preview().make(onOpenJob: { _ in }).model
        model.query = "A003"
        await model.searchNow()
        model.query = " "

        await model.searchNow()

        #expect(model.phase == .idle)
    }

    @Test
    func aFailureIsntAnEmptyResult() async {
        let clipCatalog = MockClipCatalog(error: .notConnected)
        let model = ClipSearchFeature.Factory.preview(clipCatalog: clipCatalog).make(onOpenJob: { _ in }).model
        model.query = "A003"

        await model.searchNow()

        #expect(model.phase == .failed("The Wrangle engine isn’t connected."))
    }
}

private extension ClipSearchModel {
    func searchNow() async {
        await Ambient.$clock.withValue(ImmediateClock()) {
            await search()
        }
    }
}
