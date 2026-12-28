import Foundation

/// What a camera card or sound recorder looks like from the outside. Only for names and counts: whether it's safe to
/// format is up to the daemon.
public struct CardContents: Equatable, Sendable {
    public let clips: Int
    public let photos: Int
    public let recordings: Int
    /// The camera's model, when the card says so, such as "FX3".
    public let camera: String?
    /// The day of the first clip, photo or recording.
    public let shootDate: Date?
    /// The folders that hold clips, photos or recordings, the newest first.
    public let folders: [CardFolder]

    public init(
        clips: Int,
        photos: Int,
        recordings: Int = 0,
        camera: String? = nil,
        shootDate: Date? = nil,
        folders: [CardFolder] = []
    ) {
        self.clips = clips
        self.photos = photos
        self.recordings = recordings
        self.camera = camera
        self.shootDate = shootDate
        self.folders = folders
    }

    /// Sound only, so it comes from a recorder or a wireless microphone.
    public var isAudio: Bool {
        recordings > 0 && clips == 0 && photos == 0
    }
}

public struct CardFolder: Hashable, Sendable {
    public let path: String
    public let files: Int
    /// The day of its first file.
    public let firstDate: Date?
    public let lastDate: Date?

    public init(
        path: String,
        files: Int,
        firstDate: Date? = nil,
        lastDate: Date? = nil
    ) {
        self.path = path
        self.files = files
        self.firstDate = firstDate
        self.lastDate = lastDate
    }

    public var name: String {
        URL(filePath: path).lastPathComponent
    }
}
