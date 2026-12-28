import Core
import DesignSystem
import SwiftUI

struct MenuBarPanel: View {
    @Bindable private var model: MenuBarModel
    private let onOpenApp: (Job.ID?) -> Void
    private let onClose: () -> Void

    init(
        model: MenuBarModel,
        onOpenApp: @escaping (Job.ID?) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.model = model
        self.onOpenApp = onOpenApp
        self.onClose = onClose
    }

    var body: some View {
        VStack(spacing: 0) {
            if model.draft != nil {
                ProjectForm(model: model)
                    .padding(20)
            } else {
                overview
            }
        }
        .frame(width: model.draft == nil ? 400 : 520)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var overview: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                if let card = model.card, let status = model.status {
                    CardSection(
                        model: model,
                        card: card,
                        status: status,
                        onOpenJob: { onOpenApp($0) }
                    )
                } else {
                    Label(
                        model.project == nil
                            ? "Plug in a camera card or recorder to start."
                            : "Plug in a camera card or recorder to add it.",
                        systemImage: "sdcard"
                    )
                        .foregroundStyle(.secondary)
                }

                if let message = model.errorMessage {
                    MessageRow(message, level: .problem)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)

            if let project = model.project {
                Divider()

                ProjectSection(
                    model: model,
                    project: project,
                    onOpenJob: { onOpenApp($0) }
                )
                .padding(20)
            }

            if !model.otherDrives.isEmpty || !model.ignoredDrives.isEmpty {
                Divider()

                DrivesSection(model: model)
                    .padding(20)
            }

            Divider()

            HStack {
                Button("Open Wrangle") {
                    onOpenApp(nil)
                }
                .buttonStyle(.link)

                Spacer()

                Button("Close", action: onClose)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
    }
}
