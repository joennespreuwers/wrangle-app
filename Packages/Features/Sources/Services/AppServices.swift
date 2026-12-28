import Core
import Foundation
import WrangleAPI

public struct AppServices: Sendable {
    package let engineMonitor: EngineMonitor
    package let jobStore: JobStore
    package let driveStore: DriveStore
    package let presetStore: PresetStore
    package let folderCheckStore: FolderCheckStore
    package let clipCatalog: ClipCatalog
    package let fileViewer: FileViewer
    package let volumeAccess: VolumeAccess
    package let driveSettings: DriveSettings
    package let announce: @Sendable (JobAnnouncement) async -> Void

    @MainActor
    init(engine: Engine, announce: @escaping @Sendable (JobAnnouncement) async -> Void) {
        self.engineMonitor = engine
        self.jobStore = engine
        self.driveStore = engine
        self.presetStore = engine
        self.folderCheckStore = engine
        self.clipCatalog = engine
        self.fileViewer = WorkspaceFileViewer()
        self.volumeAccess = LocalVolumeAccess()
        self.driveSettings = StoredDriveSettings()
        self.announce = announce
    }

    /// Connects to the daemon of this user, and starts it when it isn't running.
    @MainActor
    public static func live() -> Self {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "development"
        let launcher = DaemonLauncher.live()
        // Only replace a daemon when the app then starts its own. Otherwise it would restart the same old one forever.
        let startsBundled = launcher.bundled != nil && launcher.executable == launcher.bundled
        let bundledVersion = startsBundled ? info?["WrangledVersion"] as? String : nil
        let engine = Engine(
            dataDirectory: DaemonEndpoint.dataDirectory(),
            launcher: launcher,
            bundledVersion: bundledVersion,
            client: "Wrangle.app \(version)"
        )
        Task {
            await engine.start()
        }

        let announcer = NotificationAnnouncer()
        return Self(engine: engine, announce: announcer.announce)
    }
}
