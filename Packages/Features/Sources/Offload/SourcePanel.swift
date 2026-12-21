import DesignSystem
import SwiftUI

struct SourcePanel: View {
    @State private var isTargeted = false
    @State private var isChoosingFolder = false

    @Bindable private var model: OffloadModel

    init(model: OffloadModel) {
        self.model = model
    }

    var body: some View {
        Panel("Card") {
            VStack(alignment: .leading, spacing: 12) {
                if let source = model.draft.source {
                    chosenCard(source)
                } else {
                    DropWell(
                        "Drop a card or folder here",
                        symbol: "sdcard",
                        isTargeted: isTargeted
                    )

                    DriveButtons(
                        drives: model.sourceChoices,
                        symbol: "sdcard",
                        onChoose: { drive in
                            model.chooseSource([URL(filePath: drive.mount, directoryHint: .isDirectory)])
                        },
                        onChooseOther: {
                            isChoosingFolder = true
                        }
                    )
                }

                TextField(
                    "Card name",
                    text: $model.draft.cardName,
                    prompt: Text(namePrompt)
                )
                .textFieldStyle(.roundedBorder)
                .help("The name of the card’s folder on every destination")
            }
        }
        .dropDestination(
            for: URL.self,
            action: { urls, _ in
                model.chooseSource(urls)
                return true
            },
            isTargeted: { isTargeted in
                self.isTargeted = isTargeted
            }
        )
        .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
            if let url = try? result.get() {
                model.chooseSource([url])
            }
        }
    }

    private func chosenCard(_ source: String) -> some View {
        HStack {
            DriveRow(
                path: source,
                drive: model.drive(at: source),
                symbol: "sdcard"
            )

            Spacer()

            Button("Remove Card", systemImage: "xmark.circle.fill") {
                model.draft.source = nil
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
        }
    }

    private var namePrompt: String {
        guard let source = model.draft.source else {
            return "Card name, such as A001"
        }

        return URL(filePath: source).lastPathComponent
    }
}
