import Foundation

/// What a camera card looks like from the outside. Only for names and counts: whether it's safe to format is up to the
/// daemon.
public struct CardContents: Equatable, Sendable {
    public let clips: Int
    public let photos: Int
    /// The camera's model, when the card says so, such as "FX3".
    public let camera: String?
    /// The day of the first clip or photo.
    public let shootDate: Date?

    public init(
        clips: Int,
        photos: Int,
        camera: String? = nil,
        shootDate: Date? = nil
    ) {
        self.clips = clips
        self.photos = photos
        self.camera = camera
        self.shootDate = shootDate
    }
}
