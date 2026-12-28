import Core
import DesignSystem
import SwiftUI

/// The other drives, and what each is for.
struct DrivesSection: View {
    private let model: MenuBarModel

    init(model: MenuBarModel) {
        self.model = model
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Also plugged in")
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)

            ForEach(model.otherDrives) { drive in
                row(drive)
            }

            if !model.ignoredDrives.isEmpty {
                Menu("\(model.ignoredDrives.count) hidden") {
                    ForEach(model.ignoredDrives) { drive in
                        Button("Show \(drive.name)") {
                            model.setRole(nil, of: drive)
                        }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ drive: Drive) -> some View {
        HStack {
            Label(drive.name, systemImage: model.role(of: drive) == .card ? "sdcard" : "externaldrive")
                .lineLimit(1)
                .truncationMode(.middle)
                .help(drive.available.map({ "\($0.byteText) free" }) ?? drive.mount)

            Spacer()

            if model.role(of: drive) == .card {
                Button("Show Card") {
                    model.select(drive)
                }
                .buttonStyle(.link)
            }

            Menu(model.role(of: drive)?.title ?? "Choose what it’s for") {
                ForEach([DriveRole.working, .backup, .card], id: \.self) { role in
                    Button(role.title) {
                        model.setRole(role, of: drive)
                    }
                }

                Divider()

                Button("Hide This Drive") {
                    model.setRole(.ignored, of: drive)
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .foregroundStyle(.secondary)
        }
    }
}

private extension DriveRole {
    var title: String {
        switch self {
        case .card:
            "Card or recorder"

        case .working:
            "Working drive"

        case .backup:
            "Backup drive"

        case .ignored:
            "Hidden"
        }
    }
}
