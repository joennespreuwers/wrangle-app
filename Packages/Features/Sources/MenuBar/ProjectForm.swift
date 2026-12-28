import Core
import DesignSystem
import SwiftUI
import WrangleAPI

/// Names the folders for a card, and shows them before anything is made.
struct ProjectForm: View {
    @Bindable private var model: MenuBarModel

    init(model: MenuBarModel) {
        self.model = model
    }

    var body: some View {
        if let draft = Binding($model.draft) {
            VStack(alignment: .leading, spacing: 18) {
                header(draft.wrappedValue)

                fields(draft)

                folders(draft.wrappedValue)

                messages

                buttons(draft.wrappedValue)
            }
            .textFieldStyle(.roundedBorder)
            .task(id: model.request) {
                await model.plan()
            }
        }
    }

    // MARK: - Header

    private func header(_ draft: ProjectDraft) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(draft.isNewProject ? "New Project" : "Copy to a Folder")
                .font(.title3.bold())

            HStack {
                Text("On \(place(of: draft))")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if draft.isNewProject {
                    Button("Change…") {
                        Task {
                            await model.chooseProjectsFolder()
                        }
                    }
                    .buttonStyle(.link)
                }
            }
        }
    }

    private func place(of draft: ProjectDraft) -> String {
        let drives = model.destinations.map(\.name).formatted(.list(type: .and))
        return ([drives] + draft.folders.prefix(draft.baseCount)).joined(separator: " › ")
    }

    // MARK: - Fields

    private func fields(_ draft: Binding<ProjectDraft>) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 12) {
            if draft.wrappedValue.isNewProject {
                GridRow {
                    field("Client", prompt: "Optional", text: draft.client)
                    field("Project", prompt: "Such as Launch film", text: draft.project)
                }
            }

            GridRow {
                field("Camera", prompt: "Optional", text: draft.camera)
                field("Card name", prompt: "Such as A001", text: draft.cardName)
            }

            GridRow {
                DatePicker(
                    "Shoot day",
                    selection: draft.date,
                    displayedComponents: .date
                )
                .help("Filled in from the first clip on the card")

                Toggle("More than one day", isOn: draft.hasSeveralDays)
                    .help("Gives every shoot day a folder of its own")
            }
        }
    }

    private func field(_ title: String, prompt: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .fontWeight(.medium)
                .accessibilityHidden(true)

            TextField(title, text: text, prompt: Text(prompt))
                .labelsHidden()
        }
    }

    // MARK: - Folders

    private func folders(_ draft: ProjectDraft) -> some View {
        Panel("Folders") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(rows(of: draft)) { row in
                    HStack {
                        Label(row.name, systemImage: "folder.fill")
                            .foregroundStyle(row.isTarget ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                            .lineLimit(1)
                            .truncationMode(.middle)

                        if !model.existingFolders.contains(row.path) {
                            Text("new")
                                .foregroundStyle(.tint)
                        }

                        Spacer()

                        if row.isTarget, case let .ready(plan, _) = model.planState {
                            Text("\(plan.files.formatted()) files go here")
                                .foregroundStyle(.tint)
                        }
                    }
                    .padding(.leading, CGFloat(row.depth) * 20)
                }
            }
        }
    }

    private func rows(of draft: ProjectDraft) -> [FolderRow] {
        model.destinations.first.map({ draft.tree(on: $0.mount) }) ?? []
    }

    // MARK: - Messages

    @ViewBuilder
    private var messages: some View {
        switch model.planState {
        case .incomplete:
            EmptyView()

        case .planning:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)

                Text("Checking the card and drives…")
                    .foregroundStyle(.secondary)
            }

        case let .ready(plan, _):
            VStack(alignment: .leading, spacing: 8) {
                if let refusal = plan.refusal {
                    MessageRow(refusal.message.engineMessage, level: .problem)
                }

                ForEach(plan.warnings.map(\.message), id: \.self) { message in
                    MessageRow(message, level: .warning)
                }

                ForEach(plan.notes, id: \.self) { note in
                    MessageRow(note.engineMessage, level: .warning)
                }
            }

        case let .failed(message):
            MessageRow(message, level: .problem)
        }

        if let message = model.errorMessage {
            MessageRow(message, level: .problem)
        }
    }

    // MARK: - Buttons

    private func buttons(_ draft: ProjectDraft) -> some View {
        HStack {
            Spacer()

            Button("Cancel", role: .cancel) {
                model.draft = nil
                model.errorMessage = nil
            }
            .keyboardShortcut(.cancelAction)

            Button(draft.isNewProject ? "Create and Copy" : "Copy") {
                Task {
                    await model.create()
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!model.canCreate)
        }
    }
}
