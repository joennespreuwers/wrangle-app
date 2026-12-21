import SwiftUI

/// A dashed area that says what to drop on it.
struct DropWell: View {
    private let title: LocalizedStringKey
    private let symbol: String
    private let isTargeted: Bool

    init(
        _ title: LocalizedStringKey,
        symbol: String,
        isTargeted: Bool
    ) {
        self.title = title
        self.symbol = symbol
        self.isTargeted = isTargeted
    }

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.largeTitle)
                .accessibilityHidden(true)

            Text(title)
        }
        .foregroundStyle(isTargeted ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
        .frame(maxWidth: .infinity, minHeight: 88)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .foregroundStyle(isTargeted ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
        }
    }
}
