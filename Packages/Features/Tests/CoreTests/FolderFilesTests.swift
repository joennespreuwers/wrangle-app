import Core
import Testing

struct FolderFilesTests {
    @Test
    func aCardIsOneFolderHoweverDeepItIs() {
        let files = FolderFiles([
            "rushes/FX3/A001/ascmhl/0001_A001.mhl": 1,
            "rushes/FX3/A001/PRIVATE/M4ROOT/CLIP/C0001.MP4": 2,
            "rushes/FX3/_reports/A001.txt": 3,
            "audio/TX Boom/Deity_1/ascmhl/0001.mhl": 1,
            "audio/TX Boom/Deity_1/a.wav": 4,
            "assets/logo/logo.png": 5,
            "assets/music.wav": 6
        ])

        #expect(files.backupFolders == ["assets", "audio/TX Boom/Deity_1", "rushes/FX3/A001"])
        #expect(files.looseFiles.isEmpty)
    }

    @Test
    func aFolderThatWasCopiedByHandIsInTheBackupToo() {
        let files = FolderFiles([
            "rushes/A001/ascmhl/0001.mhl": 1,
            "rushes/A001/C1.MOV": 2,
            "rushes/B001/C1.MOV": 3,
            "rushes/notes.txt": 4,
            "todo.txt": 5
        ])

        #expect(files.backupFolders == ["rushes/A001", "rushes/B001"])
        // Never left out without saying so.
        #expect(files.looseFiles == ["rushes/notes.txt", "todo.txt"])
    }

    @Test
    func everyFileIsInOneFolderOrLoose() {
        let files = FolderFiles([
            "a/b/c/ascmhl/x": 1, "a/b/c/1": 1, "a/b/2": 1, "a/d/3": 1, "e/4": 1, "5": 1, "a/b/c/d/ascmhl/y": 1
        ])
        let covered = files.backupFolders.flatMap { folder in
            files.subfolder(folder).sizes.keys.map({ "\(folder)/\($0)" })
        }

        #expect(Set(covered + files.looseFiles) == Set(files.sizes.keys))
        #expect(covered.count + files.looseFiles.count == files.sizes.count)
    }

    @Test
    func theHistoryIsntMedia() {
        let files = FolderFiles(["ascmhl/1.mhl": 1, "C1.MOV": 2, "sub/ascmhl/2.mhl": 3, "ascmhl.txt": 4])
        #expect(files.media == ["C1.MOV": 2, "ascmhl.txt": 4])
    }
}
