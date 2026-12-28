import Core
import Foundation
import WrangleAPI

/// Where a card goes: a new project, or a folder that's there already.
struct ProjectDraft: Equatable {
    var place: Place
    var client = ""
    var project = ""
    var date: Date
    /// Gives every shoot day a folder of its own.
    var hasSeveralDays = false
    var camera: String
    var cardName: String

    static let rushesFolder = "rushes"

    enum Place: Equatable {
        /// The folder on the drive that projects go in. Empty for the top level.
        case newProject(projectsFolder: String)
        /// Relative to the drive.
        case folder(String, hasRushesFolder: Bool)
    }

    init(place: Place, drive: Drive, contents: CardContents?) {
        self.place = place
        self.date = contents?.shootDate ?? .now
        self.camera = contents?.camera ?? ""
        self.cardName = drive.name
    }

    var isNewProject: Bool {
        if case .newProject = place {
            true
        } else {
            false
        }
    }

    var isComplete: Bool {
        !cardName.folderName.isEmpty && (!isNewProject || !project.folderName.isEmpty)
    }

    /// The folders down to the card's own, relative to a drive.
    var folders: [String] {
        let rushes: [String]
        switch place {
        case .newProject:
            rushes = projectFolders + [Self.rushesFolder]

        case let .folder(path, hasRushesFolder):
            rushes = path.pathComponents + (hasRushesFolder ? [Self.rushesFolder] : [])
        }
        return (rushes + [hasSeveralDays ? date.dayText : "", camera.folderName]).filter({ !$0.isEmpty })
    }

    /// The project's other folders, next to the rushes. Only on the working drive.
    var otherFolders: [[String]] {
        isNewProject ? ["audio", "assets", "project", "export"].map({ projectFolders + [$0] }) : []
    }

    /// How many of ``folders`` were chosen before, so they don't need showing.
    var baseCount: Int {
        switch place {
        case let .newProject(projectsFolder):
            projectsFolder.pathComponents.count

        case let .folder(path, _):
            max(path.pathComponents.count - 1, 0)
        }
    }

    func request(source: String, drives: [Drive]) -> OffloadRequest? {
        guard isComplete, !drives.isEmpty else {
            return nil
        }

        return OffloadRequest(
            source: source,
            destinations: drives.map({ .path($0.mount) }),
            cardName: cardName.folderName,
            path: folders.isEmpty ? nil : folders.joined(separator: "/"),
            date: date.dayText
        )
    }

    private var projectFolders: [String] {
        guard case let .newProject(projectsFolder) = place else {
            return []
        }

        return projectsFolder.pathComponents
            + [client.folderName, "\(date.dayText) \(project.folderName)"].filter({ !$0.isEmpty })
    }
}

extension String {
    var pathComponents: [String] {
        split(separator: "/").map(String.init)
    }

    /// As one folder's name. A slash would make two of it, and braces are tokens to the engine.
    var folderName: String {
        let name = String(map({ "/\\:".contains($0) ? "-" : $0 }).filter({ !"{}".contains($0) }))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.allSatisfy({ $0 == "." }) ? "" : name
    }
}

private extension Date {
    /// The day on the wall, not in Greenwich. Sorts by date in the Finder.
    var dayText: String {
        var style = Date.ISO8601FormatStyle.iso8601.year().month().day()
        style.timeZone = .current
        return formatted(style)
    }
}
