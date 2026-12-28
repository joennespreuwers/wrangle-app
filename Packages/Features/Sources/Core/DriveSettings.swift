/// What the user uses a drive for.
public enum DriveRole: String, CaseIterable, Sendable {
    case card
    case working
    case backup
    case ignored
}

/// Remembers what drives are for, and how many need a copy. Drives are known by ``Drive/settingsKey``, so they can
/// mount anywhere.
@MainActor
public protocol DriveSettings: AnyObject, Sendable {
    var roles: [String: DriveRole] { get set }
    /// The folder on the drives that new projects go in, such as "2027/Client work". Empty for the top level.
    var projectsFolder: String { get set }
    /// The current one first.
    var projects: [Project] { get set }
    /// What the user called the camera or recorder that a card came from, such as "TX Boom".
    var labels: [String: String] { get set }
    /// Whether one verified copy makes a card safe to format, instead of two on separate drives. The daemon still
    /// decides; this is only what new offloads ask of it.
    var isOneCopyEnough: Bool { get set }
}

public extension DriveSettings {
    /// `nil` leaves it to the daemon, which needs two.
    var neededCopies: UInt32? {
        isOneCopyEnough ? 1 : nil
    }
}

public extension Drive {
    var settingsKey: String {
        uuid ?? mount
    }
}
