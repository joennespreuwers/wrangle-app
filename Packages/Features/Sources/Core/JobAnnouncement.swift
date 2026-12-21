/// A notification about a job that ended or needs attention.
public struct JobAnnouncement: Equatable, Sendable {
    public let jobID: Job.ID
    public let title: String
    public let message: String

    public init(
        jobID: Job.ID,
        title: String,
        message: String
    ) {
        self.jobID = jobID
        self.title = title
        self.message = message
    }
}
