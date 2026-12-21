import WrangleAPI

extension OffloadModel {
    enum PlanState: Equatable {
        /// There's no card or destination yet.
        case incomplete
        case planning
        /// The plan, and the request it's for.
        case ready(Plan, OffloadRequest)
        case failed(String)
    }

    struct PlanKey: Equatable {
        let request: OffloadRequest?
        let mounts: [String]
        let attempt: Int
    }
}
