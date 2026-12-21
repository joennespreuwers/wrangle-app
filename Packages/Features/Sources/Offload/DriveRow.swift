import Core
import DesignSystem
import SwiftUI

/// A drive, or a folder on one.
struct DriveRow: View {
    private let path: String
    private let drive: Drive?
    private let symbol: String

    init(
        path: String,
        drive: Drive?,
        symbol: String
    ) {
        self.path = path
        self.drive = drive
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(drive?.name ?? URL(filePath: path).lastPathComponent)
                    .fontWeight(.medium)

                Text(details)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .accessibilityElement(children: .combine)
        .help(path)
    }

    private var details: String {
        guard let drive else {
            return path
        }

        return if let available = drive.available, let capacity = drive.capacity {
            "\(drive.format), \(available.byteText) free of \(capacity.byteText)"
        } else {
            drive.format
        }
    }
}
