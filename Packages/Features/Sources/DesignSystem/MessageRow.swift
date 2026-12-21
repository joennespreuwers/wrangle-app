import SwiftUI

/// A message with an icon that shows how serious it is.
public struct MessageRow: View {
    private let message: String
    private let level: Level

    public init(_ message: String, level: Level) {
        self.message = message
        self.level = level
    }

    public var body: some View {
        Label(
            title: {
                Text(message)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            },
            icon: {
                Image(systemName: level.symbol)
                    .foregroundStyle(level.color)
                    .accessibilityLabel(level.label)
            }
        )
    }

    public enum Level {
        case note
        case warning
        case problem

        var symbol: String {
            switch self {
            case .note:
                "info.circle.fill"

            case .warning:
                "exclamationmark.triangle.fill"

            case .problem:
                "xmark.octagon.fill"
            }
        }

        var color: Color {
            switch self {
            case .note:
                .secondary

            case .warning:
                .orange

            case .problem:
                .red
            }
        }

        var label: LocalizedStringKey {
            switch self {
            case .note:
                "Note"

            case .warning:
                "Warning"

            case .problem:
                "Problem"
            }
        }
    }
}
