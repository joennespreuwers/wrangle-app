import Core
import SwiftUI

/// Shows when the engine can't be used, or when nothing it says is real.
struct EngineBanner: View {
    private let state: EngineState
    private let onRetry: () -> Void

    init(state: EngineState, onRetry: @escaping () -> Void) {
        self.state = state
        self.onRetry = onRetry
    }

    var body: some View {
        switch state {
        case let .connected(info) where info.isSimulated:
            banner(
                "Demo engine: nothing is copied or verified",
                message: "Every card, drive and result in this window is made up. Never format a card because of it.",
                color: .purple
            )

        case .connected:
            EmptyView()

        case .connecting:
            banner(
                "Connecting to the engine…",
                message: nil,
                color: .gray
            )

        case .unavailable(.notInstalled):
            retryBanner(
                "The Wrangle engine is missing",
                message: "This build of the app doesn’t include wrangled. Install the wrangle command line tool."
            )

        case let .unavailable(.incompatible(message)):
            retryBanner("The app and the engine don’t match", message: message)

        case let .unavailable(.notResponding(message)):
            retryBanner("The engine isn’t responding", message: message)
        }
    }

    private func retryBanner(_ title: LocalizedStringKey, message: String) -> some View {
        banner(
            title,
            message: message,
            color: .red
        ) {
            Button("Try Again", action: onRetry)
        }
    }

    private func banner(
        _ title: LocalizedStringKey,
        message: String?,
        color: Color,
        @ViewBuilder actions: () -> some View = { EmptyView() }
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.semibold)

                if let message {
                    Text(message)
                        .font(.callout)
                        .textSelection(.enabled)
                }
            }

            Spacer()

            actions()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(color.opacity(0.18))
        .background(.bar)
        .overlay(alignment: .bottom) {
            Divider()
        }
        .accessibilityElement(children: .contain)
    }
}
