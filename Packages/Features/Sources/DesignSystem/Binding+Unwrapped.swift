import SwiftUI

public extension Binding where Value: Sendable {
    /// Edits a value for as long as it's there, and gives its last value after that.
    ///
    /// A picker reads its value once more after a form is closed. `Binding(_:)` of SwiftUI crashes on that.
    @MainActor
    init?(unwrapping base: Binding<Value?>) {
        guard let value = base.wrappedValue else {
            return nil
        }

        self.init(
            get: { base.wrappedValue ?? value },
            set: { newValue in
                if base.wrappedValue != nil {
                    base.wrappedValue = newValue
                }
            }
        )
    }
}
