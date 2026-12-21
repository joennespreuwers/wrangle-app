import SwiftUI

/// Asks where the card and drives are now, for a card that came back as "NO NAME 1".
struct RelocationView: View {
    private let model: JobDetailModel

    init(model: JobDetailModel) {
        self.model = model
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Resume From Another Location")
                .font(.title2.bold())

            Text("Choose only what moved. It has to be the same card: the engine checks that.")
                .foregroundStyle(.secondary)

            if let relocation = model.relocation {
                FolderChooser(
                    title: "Card",
                    original: relocation.originalSource ?? "",
                    replacement: relocation.source,
                    onChoose: { path in
                        model.relocation?.source = path
                    }
                )

                ForEach(relocation.originalRoots.indices, id: \.self) { index in
                    FolderChooser(
                        title: "Destination \(index + 1): the folder that holds the card’s folder",
                        original: relocation.originalRoots[index],
                        replacement: relocation.destinations[index],
                        onChoose: { path in
                            model.relocation?.destinations[index] = path
                        }
                    )
                }
            }

            buttons
        }
        .padding(24)
        .frame(width: 560)
    }

    private var buttons: some View {
        HStack {
            Spacer()

            Button("Cancel", role: .cancel) {
                model.relocation = nil
            }
            .keyboardShortcut(.cancelAction)

            Button("Resume") {
                Task {
                    await model.resumeRelocated()
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(model.relocation?.hasChanges != true)
        }
    }
}

private struct FolderChooser: View {
    private let title: String
    private let original: String
    private let replacement: String?
    private let onChoose: (String) -> Void

    @State private var isChoosing = false

    init(
        title: String,
        original: String,
        replacement: String?,
        onChoose: @escaping (String) -> Void
    ) {
        self.title = title
        self.original = original
        self.replacement = replacement
        self.onChoose = onChoose
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.medium)

                Text(verbatim: replacement ?? original)
                    .font(.callout.monospaced())
                    .foregroundStyle(replacement == nil ? .secondary : .primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            Button("Choose…") {
                isChoosing = true
            }
        }
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: [.folder]) { result in
            if let url = try? result.get() {
                onChoose(url.standardizedFileURL.path(percentEncoded: false).withoutTrailingSlash)
            }
        }
    }
}

private extension String {
    var withoutTrailingSlash: String {
        count > 1 && hasSuffix("/") ? String(dropLast()) : self
    }
}
