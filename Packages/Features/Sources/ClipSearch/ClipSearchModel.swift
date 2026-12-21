import Core
import Foundation
import Observation
import WrangleAPI

@Observable
@MainActor
final class ClipSearchModel {
    var query = ""

    private(set) var phase = Phase.idle

    private let clipCatalog: ClipCatalog
    private let fileViewer: FileViewer
    private let onOpenJob: (Job.ID) -> Void

    init(
        clipCatalog: ClipCatalog,
        fileViewer: FileViewer,
        onOpenJob: @escaping (Job.ID) -> Void
    ) {
        self.clipCatalog = clipCatalog
        self.fileViewer = fileViewer
        self.onOpenJob = onOpenJob
    }

    func search() async {
        let trimmedQuery = query.trimmingCharacters(in: .whitespaces)
        guard !trimmedQuery.isEmpty else {
            phase = .idle
            return
        }

        do {
            try await Ambient.clock.sleep(for: .milliseconds(250))
            let hits = try await clipCatalog.clips(matching: trimmedQuery)
            try Task.checkCancellation()
            phase = .found(hits.map(ClipHit.init))
        } catch {
            // The search that replaced this one owns the state now.
            guard !Task.isCancelled else {
                return
            }

            phase = .failed(error.localizedDescription)
        }
    }

    func reveal(_ copy: CatalogueCopy, of hit: ClipHit) {
        fileViewer.reveal(["\(copy.root)/\(hit.clip.path)"])
    }

    func openJob(of hit: ClipHit) {
        onOpenJob(hit.clip.jobId)
    }

    enum Phase: Equatable {
        case idle
        case found([ClipHit])
        case failed(String)
    }
}

struct ClipHit: Identifiable, Equatable {
    let clip: CatalogueHit

    var id: String {
        "\(clip.jobId)/\(clip.path)"
    }
}
