import SwiftUI

public struct JobDetailFeature: Identifiable, Hashable, Sendable {
    let model: JobDetailModel

    public var id: ObjectIdentifier {
        ObjectIdentifier(model)
    }

    @MainActor
    public func makeView() -> some View {
        JobDetailView(model: model)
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
