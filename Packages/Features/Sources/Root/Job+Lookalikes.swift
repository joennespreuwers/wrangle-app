import Core
import Foundation

extension [Job] {
    /// The jobs that share both their name and their minute with another one, such as a card that's offloaded twice.
    /// Only the seconds tell them apart in the list.
    var lookalikes: Set<Job.ID> {
        let groups = Dictionary(grouping: self) { job in
            Label(title: job.title, minute: job.createdAt.map({ Int($0.timeIntervalSince1970) / 60 }))
        }
        return Set(groups.values.filter({ $0.count > 1 }).joined().map(\.id))
    }
}

private struct Label: Hashable {
    let title: String
    let minute: Int?
}
