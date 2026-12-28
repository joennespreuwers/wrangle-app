import Core
import Foundation

@MainActor
final class StoredDriveSettings: DriveSettings {
    private let defaults = UserDefaults.standard

    nonisolated init() {}

    var roles: [String: DriveRole] {
        get {
            (defaults.dictionary(forKey: "driveRoles") as? [String: String] ?? [:])
                .compactMapValues(DriveRole.init(rawValue:))
        }
        set {
            defaults.set(newValue.mapValues(\.rawValue), forKey: "driveRoles")
        }
    }

    var projectsFolder: String {
        get {
            defaults.string(forKey: "projectsFolder") ?? ""
        }
        set {
            defaults.set(newValue, forKey: "projectsFolder")
        }
    }
}
