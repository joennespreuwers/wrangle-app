import Core
import Foundation
import Observation

@Observable
@MainActor
final class StoredDriveSettings: DriveSettings {
    var roles: [String: DriveRole] {
        didSet {
            defaults.set(roles.mapValues(\.rawValue), forKey: "driveRoles")
        }
    }

    var projectsFolder: String {
        didSet {
            defaults.set(projectsFolder, forKey: "projectsFolder")
        }
    }

    var isOneCopyEnough: Bool {
        didSet {
            defaults.set(isOneCopyEnough, forKey: "isOneCopyEnough")
        }
    }

    var projects: [Project] {
        didSet {
            defaults.set(try? JSONEncoder().encode(projects), forKey: "projects")
        }
    }

    var labels: [String: String] {
        didSet {
            defaults.set(labels, forKey: "cardLabels")
        }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.roles = (defaults.dictionary(forKey: "driveRoles") as? [String: String] ?? [:])
            .compactMapValues(DriveRole.init(rawValue:))
        self.projectsFolder = defaults.string(forKey: "projectsFolder") ?? ""
        self.projects = defaults.data(forKey: "projects")
            .flatMap({ try? JSONDecoder().decode([Project].self, from: $0) }) ?? []
        self.labels = defaults.dictionary(forKey: "cardLabels") as? [String: String] ?? [:]
        self.isOneCopyEnough = defaults.bool(forKey: "isOneCopyEnough")
    }
}
