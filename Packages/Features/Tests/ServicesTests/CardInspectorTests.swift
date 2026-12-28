import Foundation
@testable import Services
import Testing

struct CardInspectorTests {
    @Test
    func readsASonyCard() throws {
        let root = try makeVolume([
            "PRIVATE/M4ROOT/CLIP/C0001.MP4": "",
            "PRIVATE/M4ROOT/CLIP/C0002.MP4": "",
            "PRIVATE/M4ROOT/CLIP/C0001M01.XML": #"<Device manufacturer="Sony" modelName="ILME-FX3"/>"#,
            "DCIM/100MSDCF/DSC0001.ARW": ""
        ])
        defer { try? FileManager.default.removeItem(at: root) }

        let contents = try #require(CardInspector(root: root).inspect())

        #expect(contents.clips == 2)
        #expect(contents.photos == 1)
        #expect(contents.camera == "FX3")
        #expect(contents.shootDate != nil)
    }

    @Test
    func aDriveWithFootageIsntACard() throws {
        let root = try makeVolume(["2026/Launch/Footage/FX3/A001/PRIVATE/C0001.MP4": ""])
        defer { try? FileManager.default.removeItem(at: root) }

        #expect(CardInspector(root: root).inspect() == nil)
    }

    @Test(arguments: ["DCIM", "private", "A001_0001.RDM", "A001R1AB", "A_0001_1AB2"])
    func recognizesWhatCamerasMake(name: String) {
        #expect(CardInspector.isCameraFolder(name))
    }

    @Test(arguments: ["Footage", "2026", "_reports", "A001", "Projects"])
    func leavesOtherFoldersAlone(name: String) {
        #expect(!CardInspector.isCameraFolder(name))
    }

    private func makeVolume(_ files: [String: String]) throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "wrangle-card-\(UUID().uuidString)", directoryHint: .isDirectory)
        for (path, text) in files {
            let file = root.appending(path: path)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data(text.utf8).write(to: file)
        }
        return root
    }
}
