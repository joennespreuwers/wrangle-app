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

    // MARK: - Rendering

    @MainActor
    public func makeView() -> some View {
        RootView(model: model)
            .id(id)
    }

    // MARK: - Hashable

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
