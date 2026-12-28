import DesignSystem
import SwiftUI
import WrangleAPI

struct FilesPanel: View {
    private let files: [FileResult]

    @State private var showsProblemsOnly = false

    init(files: [FileResult]) {
        self.files = files
    }

    var body: some View {
        Panel("Files") {
            VStack(alignment: .leading, spacing: 10) {
                if files.contains(where: { !$0.isVerified }) {
                    Toggle("Only files with a problem", isOn: $showsProblemsOnly)
                }

                Table(rows) {
                    TableColumn("File") { row in
                        Text(verbatim: row.file.path)
                            .help(row.file.path)
                    }
                    .width(min: 200, ideal: 340)

                    TableColumn("Size") { row in
                        Text(row.file.size.byteText)
                            .monospacedDigit()
                    }
                    .width(80)

                    TableColumn("Result") { row in
                        Label(row.file.resultText, systemImage: row.file.isVerified ? "checkmark" : "xmark")
                            .foregroundStyle(row.file.isVerified ? AnyShapeStyle(.primary) : AnyShapeStyle(.red))
                            .help(row.file.resultText)
                    }

                    TableColumn("Hash") { row in
                        Text(verbatim: row.file.sourceHash.map({ "\($0.algo.rawValue):\($0.bytes)" }) ?? "")
                            .font(.callout.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
                .frame(height: 260)
            }
        }
    }

    private var rows: [FileRow] {
        files.filter({ !showsProblemsOnly || !$0.isVerified }).map(FileRow.init)
    }
}

private struct FileRow: Identifiable {
    let file: FileResult

    var id: String {
        file.path
    }
}

private extension FileResult {
    var isVerified: Bool {
        sourceError == nil && !destinations.isEmpty && destinations.allSatisfy({ $0.status == .verified })
    }

    var resultText: String {
        if let sourceError {
            return "Card: \(sourceError)"
        }

        for destination in destinations {
            if case let .failed(failure) = destination.status {
                return failure.reason.inAppTerms
            }
        }

        return if isVerified {
            "Verified"
        } else if destinations.contains(where: { $0.status == .pending }) {
            "Incomplete"
        } else {
            "Not verified"
        }
    }
}
