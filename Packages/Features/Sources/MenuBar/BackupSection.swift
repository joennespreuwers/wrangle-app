import Core
import DesignSystem
import SwiftUI

/// Whether the project is on the backup drives too.
struct BackupSection: View {
    private let model: MenuBarModel

    init(model: MenuBarModel) {
        self.model = model
    }

    var body: some View {
        if let route = model.backupRoute {
            VStack(alignment: .leading, spacing: 8) {
                status(route)

                ForEach(model.backup.problems, id: \.self) { problem in
                    MessageRow(problem, level: .problem)
                }

                if model.backup.looseFiles > 0, !route.backups.isEmpty {
                    let count = model.backup.looseFiles
                    MessageRow(
                        count == 1
                            ? "1 file next to the project’s folders isn’t in the backup. Put it in a folder."
                            : "\(count) files next to the project’s folders aren’t in the backup. "
                            + "Put them in a folder.",
                        level: .warning
                    )
                }
            }
            .padding(.top, 6)
        }
    }

    @ViewBuilder
    private func status(_ route: ProjectBackup.Route) -> some View {
        let names = route.backups.map(\.name).formatted(.list(type: .and))
        switch model.backup.state {
        case .notFound:
            MessageRow("This project isn’t on \(route.working.name).", level: .warning)

        case .checked(_, total: 0):
            EmptyView()

        case .checked where route.backups.isEmpty:
            Text("No backup drive. Plug one in, and choose “Backup drive” for it below.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

        case .unknown:
            if !route.backups.isEmpty {
                Text("Comparing with \(names)…")
                    .foregroundStyle(.secondary)
            }

        case .checked([], _):
            Label("Every folder is verified on \(names).", systemImage: "externaldrive.badge.checkmark")
                .fixedSize(horizontal: false, vertical: true)

        case let .checked(missing, total):
            HStack(alignment: .firstTextBaseline) {
                Text("\(missing.count) of \(total) folders not verified on \(names).")
                    .fixedSize(horizontal: false, vertical: true)
                    .help(missing.joined(separator: "\n"))

                Spacer()

                Button("Back Up", action: model.backUp)
                    .disabled(!model.canBackUp)
                    .help(model.canBackUp ? "" : "Wait until the offloads are done")
            }

        case let .running(folder, number, total):
            HStack(alignment: .firstTextBaseline) {
                Text("Backing up \(number) of \(total): \(folder)")
                    .lineLimit(2)
                    .truncationMode(.middle)

                Spacer()

                Button(model.backup.isStopping ? "Stopping…" : "Stop", action: model.backup.stop)
                    .disabled(model.backup.isStopping)
                    .help("Stops after this folder")
            }
        }
    }
}
