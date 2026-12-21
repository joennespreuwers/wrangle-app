import DesignSystem
import SwiftUI
import WrangleAPI

struct DestinationsPanel: View {
    private let model: OffloadModel

    @State private var isTargeted = false
    @State private var isChoosingFolder = false

    init(model: OffloadModel) {
        self.model = model
    }

    var body: some View {
        Panel("Copy To") {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(model.preset?.destinations.map(\.title) ?? [], id: \.self) { destination in
                    presetRow(destination)
                }

                ForEach(model.draft.destinations, id: \.self) { path in
                    chosenRow(path)
                }

                if isEmpty {
                    DropWell(
                        "Drop drives or folders here",
                        symbol: "externaldrive",
                        isTargeted: isTargeted
                    )
                }

                DriveButtons(
                    drives: model.destinationChoices,
                    symbol: "plus",
                    onChoose: { drive in
                        model.addDestinations([URL(filePath: drive.mount, directoryHint: .isDirectory)])
                    },
                    onChooseOther: {
                        isChoosingFolder = true
                    }
                )
            }
        }
        .dropDestination(
            for: URL.self,
            action: { urls, _ in
                model.addDestinations(urls)
                return true
            },
            isTargeted: { isTargeted in
                self.isTargeted = isTargeted
            }
        )
        .fileImporter(
            isPresented: $isChoosingFolder,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: true
        ) { result in
            if let urls = try? result.get() {
                model.addDestinations(urls)
            }
        }
    }

    private func presetRow(_ destination: String) -> some View {
        HStack {
            Label(destination, systemImage: "externaldrive")

            Spacer()

            Text("From preset")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func chosenRow(_ path: String) -> some View {
        HStack {
            DriveRow(
                path: path,
                drive: model.drive(at: path),
                symbol: "externaldrive"
            )

            Spacer()

            Button("Remove Destination", systemImage: "xmark.circle.fill") {
                model.removeDestination(path)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
        }
    }

    private var isEmpty: Bool {
        model.draft.destinations.isEmpty && model.preset?.destinations.isEmpty != false
    }
}
