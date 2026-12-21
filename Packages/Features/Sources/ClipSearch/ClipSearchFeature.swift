import SwiftUI

public struct ClipSearchFeature: Identifiable, Hashable, Sendable {
    let model: ClipSearchModel

    public var id: ObjectIdentifier {
        ObjectIdentifier(model)
    }

    @MainActor
    public func makeView() -> some View {
        ClipSearchView(model: model)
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
