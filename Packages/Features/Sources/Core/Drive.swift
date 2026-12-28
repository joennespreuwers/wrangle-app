import WrangleAPI

/// A mounted volume, with its size when macOS knows it.
public struct Drive: Identifiable, Hashable, Sendable {
    public let mount: String
    public let label: String?
    public let uuid: String?
    public let format: String
    public private(set) var capacity: Int64?
    public private(set) var available: Int64?

    public var id: String {
        mount
    }

    public var name: String {
        label ?? mount
    }

    /// The Mac's own disk. Never a camera card.
    public var isStartupDisk: Bool {
        mount == "/"
    }

    public init(
        volume: Volume,
        capacity: Int64? = nil,
        available: Int64? = nil
    ) {
        self.mount = volume.mount
        self.label = volume.label
        self.uuid = volume.uuid
        self.format = volume.fs.title
        self.capacity = capacity
        self.available = available
    }

    /// The same drive, with its size measured again.
    public func measured(capacity: Int64?, available: Int64?) -> Self {
        var copy = self
        copy.capacity = capacity
        copy.available = available
        return copy
    }
}

private extension FsType {
    var title: String {
        switch self {
        case .apfs:
            "APFS"

        case .hfs:
            "HFS+"

        case .exfat:
            "exFAT"

        case .ntfs:
            "NTFS"

        case .ext4:
            "ext4"

        case .smb:
            "SMB"

        case .nfs:
            "NFS"

        case .fat:
            "FAT32"

        case let .other(name), let .unrecognized(name):
            name
        }
    }
}
