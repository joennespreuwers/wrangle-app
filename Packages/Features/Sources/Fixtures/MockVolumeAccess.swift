#if DEBUG
import Core
import Foundation

public actor MockVolumeAccess: VolumeAccess {
    public private(set) var ejected = [String]()
    public private(set) var createdFolders = [String]()

    private let contents: [String: CardContents]
    private let folders: Set<String>
    private let chosenFolder: String?

    public init(
        contents: [String: CardContents] = ["/Volumes/A004": .mock],
        folders: Set<String> = [],
        chosenFolder: String? = nil
    ) {
        self.contents = contents
        self.folders = folders
        self.chosenFolder = chosenFolder
    }

    public func cardContents(of mount: String) -> CardContents? {
        contents[mount]
    }

    public func existingFolders(among paths: [String]) -> Set<String> {
        folders.intersection(paths)
    }

    public func createFolder(_ path: String) {
        createdFolders.append(path)
    }

    public func eject(_ mount: String) {
        ejected.append(mount)
    }

    @MainActor
    public func chooseFolder(message _: String, startingAt _: String?) async -> String? {
        chosenFolder
    }
}

@MainActor
public final class MockDriveSettings: DriveSettings {
    public var roles: [String: DriveRole]
    public var projectsFolder: String

    public nonisolated init(
        roles: [String: DriveRole] = ["AAAA-1111": .working, "BBBB-2222": .backup],
        projectsFolder: String = ""
    ) {
        self.roles = roles
        self.projectsFolder = projectsFolder
    }
}

public extension CardContents {
    static let mock = Self(
        clips: 48,
        photos: 0,
        camera: "FX3",
        shootDate: Date(timeIntervalSince1970: 1_797_860_000)
    )
}
#endif
