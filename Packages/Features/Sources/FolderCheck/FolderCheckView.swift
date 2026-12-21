import DesignSystem
import SwiftUI

struct FolderCheckView: View {
    @State private var isChoosing = false

    @Bindable private var model: FolderCheckModel

    init(model: FolderCheckModel) {
        self.model = model
    }

    var body: some View {
        Group {
            if model.checks.isEmpty {
                ContentUnavailableView(
                    label: {
                        Label("Check a Copy", systemImage: "checkmark.seal")
                    },
                    description: {
                        Text("Compares every file in a card’s folder with its MHL. Drop one here, or choose it.")
                    },
                    actions: {
                        Button("Choose Folder…") {
                            isChoosing = true
                        }
                    }
                )
            } else {
                List(model.checks) { check in
                    CheckRow(check: check, model: model)
                        .padding(.vertical, 6)
                }
            }
        }
        .navigationTitle("Check a Copy")
        .toolbar {
            Button("Choose Folder…", systemImage: "plus") {
                isChoosing = true
            }
            .help("Check a folder against its MHL")
        }
        .dropDestination(for: URL.self) { urls, _ in
            start(urls)
            return true
        }
        .fileImporter(
            isPresented: $isChoosing,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: true
        ) { result in
            if let urls = try? result.get() {
                start(urls)
            }
        }
        .errorAlert("The Check Didn’t Start", message: $model.errorMessage)
        .task {
            await model.follow()
        }
    }

    private func start(_ urls: [URL]) {
        Task {
            await model.start(urls)
        }
    }
}
