import SwiftUI

public struct RootFeature: Identifiable, Hashable, Sendable {
    let model: RootModel

    public var id: ObjectIdentifier {
        ObjectIdentifier(model)
    }

    // MARK: - Intents

    @MainActor
    public func openNewOffload() {
        model.selection = .offload
    }

    /// Follows cards and offloads from the menu bar, also when the window is closed.
    @MainActor
    public func showInMenuBar() {
        model.start()
        model.menuBar.show()
    }

    // MARK: - Rendering

    @MainActor
    public func makeView() -> some View {
        RootView(model: model)
            .id(id)
    }

    @MainActor
    public func makeSettingsView() -> some View {
        SettingsView(settings: model.settings)
    }

    // MARK: - Hashable

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
