import Core
import DesignSystem
import SwiftUI

/// The drives that can be chosen, one click each, and a way to choose any other folder.
struct DriveButtons: View {
    private let drives: [Drive]
    private let symbol: String
    private let onChoose: (Drive) -> Void
    private let onChooseOther: () -> Void

    init(
        drives: [Drive],
        symbol: String,
        onChoose: @escaping (Drive) -> Void,
        onChooseOther: @escaping () -> Void
    ) {
        self.drives = drives
        self.symbol = symbol
        self.onChoose = onChoose
        self.onChooseOther = onChooseOther
    }

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 130), spacing: 8)],
            alignment: .leading,
            spacing: 8
        ) {
            ForEach(drives) { drive in
                Button(
                    action: {
                        onChoose(drive)
                    },
                    label: {
                        Label(drive.name, systemImage: symbol)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                )
                .help(help(for: drive))
            }

            Button("Other Folder…", action: onChooseOther)
        }
    }

    private func help(for drive: Drive) -> String {
        guard let available = drive.available else {
            return drive.mount
        }

        return "\(drive.mount), \(available.byteText) free"
    }
}
