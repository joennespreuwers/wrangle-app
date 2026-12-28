import Root
import Services
import SwiftUI

@main
struct WrangleApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    private let root: RootFeature

    init() {
        let root = RootFeature.Factory(services: .live()).make()
        self.root = root
        delegate.onLaunch = root.showInMenuBar
    }

    var body: some Scene {
        WindowGroup {
            root.makeView()
        }
        .defaultSize(width: 1_080, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Offload", action: root.openNewOffload)
                    .keyboardShortcut("n")
            }
        }

        Settings {
            root.makeSettingsView()
        }
    }
}
