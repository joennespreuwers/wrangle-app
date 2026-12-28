import Core
import Fixtures
import Foundation
@testable import MenuBar
import Testing
import WrangleAPI

struct ProjectDraftTests {
    @Test
    func aNewProjectGetsItsFolders() throws {
        var draft = try makeDraft(place: .newProject(projectsFolder: "2026/Client work"))
        draft.client = "WKDAY"
        draft.project = "Launch"

        #expect(draft.folders == ["2026", "Client work", "WKDAY", "2026-12-26 Launch", "rushes", "FX3"])
        let rows = draft.tree(on: "/Volumes/T7")
        #expect(rows.map(\.name) == ["WKDAY", "2026-12-26 Launch", "rushes", "FX3", "A004", "audio", "assets", "project", "export"])
        #expect(rows.map(\.depth) == [0, 1, 2, 3, 4, 2, 2, 2, 2])
        #expect(rows.first(where: \.isTarget)?.path == """
        /Volumes/T7/2026/Client work/WKDAY/2026-12-26 Launch/rushes/FX3/A004
        """)
        #expect(rows.last?.path == "/Volumes/T7/2026/Client work/WKDAY/2026-12-26 Launch/export")

        let request = draft.request(source: "/Volumes/A004", drives: [Drive].mocks.suffix(2))
        #expect(request?.destinations == [.path("/Volumes/SHUTTLE_1"), .path("/Volumes/RAID_01")])
        #expect(request?.path == "2026/Client work/WKDAY/2026-12-26 Launch/rushes/FX3")
        #expect(request?.cardName == "A004")
        #expect(request?.date == "2026-12-26")
    }

    @Test
    func everyShootDayCanHaveItsOwnFolder() throws {
        var draft = try makeDraft(place: .folder("WKDAY/Launch", hasRushesFolder: true))
        draft.hasSeveralDays = true

        #expect(draft.folders == ["WKDAY", "Launch", "rushes", "2026-12-26", "FX3"])
        #expect(draft.tree(on: "/Volumes/T7").first?.name == "Launch")
        #expect(draft.otherFolders.isEmpty)
    }

    @Test
    func aProjectNeedsAName() throws {
        var draft = try makeDraft(place: .newProject(projectsFolder: ""))
        #expect(!draft.isComplete)
        draft.project = " .. "
        #expect(!draft.isComplete)
        draft.project = "Launch"
        #expect(draft.isComplete)
        draft.cardName = " "
        #expect(!draft.isComplete)
    }

    @Test
    func aNameIsAlwaysOneFolder() {
        #expect("AC/DC: live {date}".folderName == "AC-DC- live date")
        #expect("..".folderName.isEmpty)
    }

    private func makeDraft(place: ProjectDraft.Place) throws -> ProjectDraft {
        let day = try #require(Calendar(identifier: .gregorian).date(
            from: DateComponents(
                year: 2_026,
                month: 12,
                day: 26,
                hour: 0,
                minute: 5
            )
        ))
        return ProjectDraft(
            place: place,
            drive: [Drive].mocks[1],
            contents: CardContents(
                clips: 48,
                photos: 0,
                camera: "FX3",
                shootDate: day
            )
        )
    }
}
