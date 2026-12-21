import Core
import Foundation
import Observation
import WrangleAPI

@Observable
@MainActor
final class FolderCheckModel {
    var errorMessage: String?

    private(set) var checks = [VerifyTask]()

    private let folderCheckStore: FolderCheckStore

    nonisolated init(folderCheckStore: FolderCheckStore) {
        self.folderCheckStore = folderCheckStore
    }

    func follow() async {
        for await newChecks in await folderCheckStore.checks() {
            checks = newChecks
        }
    }

    func start(_ urls: [URL]) async {
        for url in urls {
            do {
                _ = try await folderCheckStore.startCheck(
                    path: url.standardizedFileURL.path(percentEncoded: false)
                )
            } catch {
                errorMessage = error.localizedDescription
                return
            }
        }
    }

    func cancel(_ check: VerifyTask) async {
        do {
            try await folderCheckStore.cancelCheck(id: check.id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
