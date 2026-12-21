import SwiftUI

public extension View {
    /// Shows a message until it's dismissed, which sets it to `nil`.
    func errorAlert(_ title: LocalizedStringKey, message: Binding<String?>) -> some View {
        alert(
            title,
            isPresented: Binding(
                get: { message.wrappedValue != nil },
                set: { isPresented in
                    if !isPresented {
                        message.wrappedValue = nil
                    }
                }
            ),
            presenting: message.wrappedValue,
            actions: { _ in },
            message: { Text($0) }
        )
    }
}
