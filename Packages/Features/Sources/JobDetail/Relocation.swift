import Core
import Foundation
import WrangleAPI

/// Where the card and the drives of a job are now, when that differs from when it started.
struct Relocation: Identifiable, Equatable {
    let id = UUID()
    let originalSource: String?
    /// The folder of the card on each destination. Empty when the job has no report yet.
    let originalRoots: [String]

    var source: String?
    /// The new folder that holds the card's folder, by the position of the destination.
    var destinations = [Int: String]()

    init(job: Job) {
        self.originalSource = job.source
        self.originalRoots = job.report?.destinations.map(\.root) ?? []
    }

    var hasChanges: Bool {
        source != nil || !destinations.isEmpty
    }

    func resumeParams(jobID: Job.ID) -> ResumeParams {
        let moved = destinations.sorted(by: { $0.key < $1.key }).map { index, path in
            MovedDestination(destination: UInt32(index), path: path)
        }
        return ResumeParams(
            jobId: jobID,
            source: source,
            movedDestinations: moved.isEmpty ? nil : moved
        )
    }
}
