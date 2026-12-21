import Core
import DesignSystem
import SwiftUI

struct JobHeader: View {
    private let job: Job

    init(job: Job) {
        self.job = job
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(job.title)
                .font(.largeTitle.bold())

            Text(details)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
    }

    private var details: String {
        var parts = [String]()
        if let source = job.source {
            parts.append(source)
        }
        if let createdAt = job.createdAt {
            parts.append(createdAt.formatted(date: .abbreviated, time: .shortened))
        }
        if let report = job.report {
            parts.append("\(report.files.count.formatted()) files, \(report.totalBytes.byteText)")
        } else if let scan = job.scan {
            parts.append("\(scan.files.formatted()) files, \(scan.bytes.byteText)")
        }
        return parts.joined(separator: " · ")
    }
}
