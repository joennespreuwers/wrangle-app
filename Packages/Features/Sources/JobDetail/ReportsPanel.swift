import DesignSystem
import SwiftUI
import WrangleAPI

struct ReportsPanel: View {
    private let reports: [ReportWritten]
    private let model: JobDetailModel

    init(reports: [ReportWritten], model: JobDetailModel) {
        self.reports = reports
        self.model = model
    }

    var body: some View {
        Panel("Reports") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(reports, id: \.path) { report in
                    if let error = report.error {
                        MessageRow("\(report.path) wasn’t written: \(error)", level: .warning)
                    } else {
                        row(report.path)
                    }
                }
            }
        }
    }

    private func row(_ path: String) -> some View {
        HStack {
            Text(verbatim: path)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(path)

            Spacer()

            Button("Open") {
                model.open(path)
            }

            Button("Show in Finder", systemImage: "magnifyingglass") {
                model.reveal([path])
            }
            .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
    }
}
