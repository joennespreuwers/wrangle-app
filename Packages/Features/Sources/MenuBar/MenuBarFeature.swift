import Core
import SwiftUI

/// Wrangle in the menu bar: what's on the card, where it goes, and whether it can be formatted.
public struct MenuBarFeature: Identifiable, Hashable, Sendable {
    let model: MenuBarModel
    let item: MenuBarItem

    public var id: ObjectIdentifier {
        ObjectIdentifier(model)
    }

    @MainActor
    public func show() {
        item.show()
    }

    // MARK: - Hashable

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
