import SwiftUI

public struct PresetListFeature: Identifiable, Hashable, Sendable {
    let model: PresetListModel

    public var id: ObjectIdentifier {
        ObjectIdentifier(model)
    }

    @MainActor
    public func makeView() -> some View {
        PresetListView(model: model)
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
