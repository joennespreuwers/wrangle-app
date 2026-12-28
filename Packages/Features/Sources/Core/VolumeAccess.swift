/// Looks at drives, and does the few things to them that aren't the daemon's work.
public protocol VolumeAccess: Sendable {
    /// `nil` when the volume doesn't look like a camera card. Never writes to it.
    func cardContents(of mount: String) async -> CardContents?
    /// The ones that are there already.
    func existingFolders(among paths: [String]) async -> Set<String>
    func createFolder(_ path: String) async throws
    func eject(_ mount: String) async throws
    /// Asks the user for a folder. `nil` when they cancel.
    @MainActor func chooseFolder(message: String, startingAt path: String?) async -> String?
}
