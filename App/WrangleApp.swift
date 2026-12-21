import Root
import Services
import SwiftUI

@main
struct WrangleApp: App {
    private let root: RootFeature

    init() {
        self.root = RootFeature.Factory(services: .live()).make()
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
    }
}
