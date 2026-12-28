/// What the user uses a drive for.
public enum DriveRole: String, CaseIterable, Sendable {
    case card
    case working
    case backup
    case ignored
}

/// Remembers what drives are for. Drives are known by ``Drive/settingsKey``, so they can mount anywhere.
@MainActor
public protocol DriveSettings: AnyObject, Sendable {
    var roles: [String: DriveRole] { get set }
    /// The folder on the drives that new projects go in, such as "2027/Client work". Empty for the top level.
    var projectsFolder: String { get set }
}

public extension Drive {
    var settingsKey: String {
        uuid ?? mount
    }
}
