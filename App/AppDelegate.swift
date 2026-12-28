import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The menu bar isn't there yet when the app is initialized.
    var onLaunch: () -> Void = {}

    func applicationDidFinishLaunching(_: Notification) {
        onLaunch()
    }

    /// Cards keep coming after the window is closed.
    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool {
        false
    }
}
