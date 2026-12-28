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

        let request = draft.request(source: "/Volumes/A004", drives: [Drive].mocks.suffix(2), copies: nil)
        #expect(request?.destinations == [.path("/Volumes/SHUTTLE_1"), .path("/Volumes/RAID_01")])
        #expect(request?.path == "2026/Client work/WKDAY/2026-12-26 Launch/rushes/FX3")
        #expect(request?.cardName == "A004")
        #expect(request?.date == "2026-12-26")
    }

    @Test
    func everyShootDayCanHaveItsOwnFolder() throws {
        var draft = try makeDraft(place: .project(Project(folder: "WKDAY/Launch")))
        draft.hasSeveralDays = true

        #expect(draft.folders == ["WKDAY", "Launch", "rushes", "2026-12-26", "FX3"])
        #expect(draft.tree(on: "/Volumes/T7").first?.name == "Launch")
        #expect(draft.otherFolders.isEmpty)
    }

    @Test
    func aRecorderAddsItsNewestFolderToTheAudio() throws {
        let today = CardFolder(path: "/Volumes/A004/Deity_20261228", files: 5)
        let earlier = CardFolder(path: "/Volumes/A004/Deity_20261216", files: 9)
        let recorder = CardContents(
            clips: 0,
            photos: 0,
            recordings: 14,
            folders: [today, earlier]
        )
        let drive = [Drive].mocks[1]
        var draft = ProjectDraft(
            place: .project(Project(folder: "Launch")),
            drive: drive,
            contents: recorder,
            label: "TX Boom"
        )

        var request = draft.request(source: drive.mount, drives: [Drive].mocks.suffix(1), copies: nil)
        #expect(request?.source == today.path)
        #expect(request?.path == "Launch/audio/TX Boom")
        #expect(request?.cardName == "Deity_20261228")

        draft.choose(nil, on: drive, contents: recorder)
        request = draft.request(source: drive.mount, drives: [Drive].mocks.suffix(1), copies: nil)
        #expect(request?.source == "/Volumes/A004")
        #expect(request?.cardName == "A004")

        draft.cardName = "Boom day 1"
        draft.choose(earlier, on: drive, contents: recorder)
        #expect(draft.cardName == "Boom day 1")
    }

    @Test
    func aNumberIsOnlyForTheFolderThatWasTaken() throws {
        var draft = try makeDraft(place: .project(Project(folder: "Launch")))
        #expect(!draft.isNumbered)
        draft.addNumber()
        #expect(draft.isNumbered)
        let drives = [Drive].mocks.suffix(1).map(\.self)
        #expect(draft.request(source: "/Volumes/A004", drives: drives, copies: nil)?.existing == .suffix)

        draft.cardName = "A005"

        #expect(!draft.isNumbered)
        #expect(draft.request(source: "/Volumes/A004", drives: drives, copies: nil)?.existing == nil)
    }

    @Test
    func onlyFoldersInTheProjectAreInIt() {
        let project = Project(folder: "2026/Launch")
        #expect(project.path(of: "/Volumes/T7/2026/Launch/rushes/A001") == ["rushes", "A001"])
        #expect(project.path(of: "/Volumes/T7/2026/Launch 2/rushes/A001") == nil)
        #expect(project.path(of: "/Volumes/T7/old/2026/Launch/rushes/A001") == nil)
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
