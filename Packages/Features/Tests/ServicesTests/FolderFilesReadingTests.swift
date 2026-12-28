import Core
import Foundation
@testable import Services
import Testing

struct FolderFilesReadingTests {
    @Test
    func readsWhatTheDaemonCopies() throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "wrangle-files-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        for (path, text) in ["a/C1.MOV": "12345", "a/._C1.MOV": "x", ".DS_Store": "x", "a/b/.deity": "123"] {
            let file = root.appending(path: path)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data(text.utf8).write(to: file)
        }
        try FileManager.default.createSymbolicLink(
            at: root.appending(path: "link"),
            withDestinationURL: root.appending(path: "a")
        )

        #expect(FolderFiles(contentsOf: root)?.sizes == ["a/C1.MOV": 5, "a/b/.deity": 3])
        #expect(FolderFiles(contentsOf: root.appending(path: "gone")) == nil)
    }
}
