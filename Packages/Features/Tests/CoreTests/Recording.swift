@testable import Core
import Foundation
import WrangleAPI

/// An event stream that a real daemon sent, from `Vendor/wrangle/api/fixtures`.
struct Recording {
    let events: [Event]
    let detail: JobDetail?

    var jobID: String {
        detail?.jobId ?? ""
    }

    /// The job after every event.
    var job: Job {
        events.reduce(into: Job(id: jobID), { $0.apply($1) })
    }

    init(named name: String) throws {
        let repository = URL(filePath: #filePath).appending(path: "../../../../..").standardizedFileURL
        let file = repository.appending(path: "Vendor/wrangle/api/fixtures/\(name).jsonl")
        let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n").map({ Data($0.utf8) })
        let decoder = JSONDecoder()

        var allEvents = [Event]()
        var lastDetail: JobDetail?
        for line in lines {
            if let last = try? decoder.decode(DetailLine.self, from: line) {
                lastDetail = last.detail
            } else {
                try allEvents.append(decoder.decode(EventEnvelope.self, from: line).event)
            }
        }
        self.events = allEvents
        self.detail = lastDetail
    }
}

private struct DetailLine: Decodable {
    let detail: JobDetail

    enum CodingKeys: String, CodingKey {
        case detail = "job_detail"
    }
}
