import Core
import Foundation
import WrangleAPI

/// What a card adds to a project.
enum MediaKind: String, CaseIterable {
    case rushes
    case audio

    var folder: String {
        rawValue
    }
}

/// Where a card goes: a new project, or one that's there already.
struct ProjectDraft: Equatable {
    var place: Place
    var kind: MediaKind
    var client = ""
    var project = ""
    var date: Date
    /// Gives every shoot day a folder of its own.
    var hasSeveralDays = false
    /// The camera or recorder.
    var label: String
    /// A folder on the card, or `nil` for all of it.
    var folder: CardFolder?
    var cardName: String
    /// Where another card is already, so this one gets a number after its name.
    private var takenFolder: [String]?

    enum Place: Equatable {
        /// The folder on the drive that projects go in. Empty for the top level.
        case newProject(projectsFolder: String)
        case project(Project)
    }

    init(
        place: Place,
        drive: Drive,
        contents: CardContents?,
        label: String? = nil
    ) {
        self.place = place
        let isAudio = contents?.isAudio == true
        self.kind = isAudio ? .audio : .rushes
        // Recorders keep the folders of earlier shoots. A card needs all of it to become safe to format.
        let folders = contents?.folders ?? []
        self.folder = isAudio && folders.count > 1 ? folders.first : nil
        self.date = (folder?.firstDate ?? contents?.shootDate) ?? .now
        self.label = contents?.camera ?? label ?? (isAudio ? drive.name : "")
        self.cardName = folder?.name ?? drive.name
        if case let .project(project) = place {
            self.hasSeveralDays = project.hasSeveralDays
        }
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

    /// The project's own folder, relative to a drive.
    var projectFolders: [String] {
        switch place {
        case let .newProject(projectsFolder):
            projectsFolder.pathComponents
                + [client.folderName, "\(date.dayText) \(project.folderName)"].filter({ !$0.isEmpty })

        case let .project(project):
            project.folder.pathComponents
        }
    }

    /// The folders down to the card's own, relative to a drive.
    var folders: [String] {
        projectFolders + [kind.folder]
            + [hasSeveralDays ? date.dayText : "", label.folderName].filter({ !$0.isEmpty })
    }

    /// The project's other folders. Only on the working drive.
    var otherFolders: [[String]] {
        isNewProject
            ? ["rushes", "audio", "assets", "project", "export"]
            .filter({ $0 != kind.folder })
            .map({ projectFolders + [$0] })
            : []
    }

    /// How many of ``folders`` were chosen before, so they don't need showing.
    var baseCount: Int {
        switch place {
        case let .newProject(projectsFolder):
            projectsFolder.pathComponents.count

        case .project:
            max(projectFolders.count - 1, 0)
        }
    }

    /// Another card with this name is in the project already.
    var isNumbered: Bool {
        takenFolder == cardFolder
    }

    mutating func addNumber() {
        takenFolder = cardFolder
    }

    private var cardFolder: [String] {
        folders + [cardName.folderName]
    }

    /// Takes a part of the card, or all of it. A name that the user typed stays.
    mutating func choose(_ newFolder: CardFolder?, on drive: Drive, contents: CardContents?) {
        if cardName == folder?.name ?? drive.name {
            cardName = newFolder?.name ?? drive.name
        }
        folder = newFolder
        date = (newFolder?.firstDate ?? contents?.shootDate) ?? date
    }

    func request(source: String, drives: [Drive], copies: UInt32?) -> OffloadRequest? {
        guard isComplete, !drives.isEmpty else {
            return nil
        }

        return OffloadRequest(
            source: folder?.path ?? source,
            destinations: drives.map({ .path($0.mount) }),
            cardName: cardName.folderName,
            path: folders.joined(separator: "/"),
            date: date.dayText,
            copies: copies,
            existing: isNumbered ? .suffix : nil
        )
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
