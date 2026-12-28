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
        if let draft = Binding(unwrapping: $model.draft) {
            VStack(alignment: .leading, spacing: 18) {
                header(draft.wrappedValue)

                fields(draft)

                folders(draft.wrappedValue)

                if !draft.wrappedValue.isNewProject, model.isProjectNotFound, let drive = model.workingDrive {
                    MessageRow(
                        "This project isn’t on \(drive.name) yet, so its folders are made there. "
                            + "Is this the right drive?",
                        level: .warning
                    )
                }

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
            Text(draft.isNewProject ? "New Project" : "Add to Project")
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
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("Goes in", selection: draft.kind) {
                    ForEach(MediaKind.allCases, id: \.self) { kind in
                        Text(kind.rawValue.capitalized)
                            .tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()

                Spacer()

                folderPicker(draft.wrappedValue)
            }

            names(draft)
        }
    }

    /// Recorders and some cameras keep folders of earlier days.
    @ViewBuilder
    private func folderPicker(_ draft: ProjectDraft) -> some View {
        if let card = model.card, let contents = model.contents(of: card), !contents.folders.isEmpty {
            Picker("Copy", selection: Binding(
                get: { draft.folder },
                // Passing the method itself crashes the compiler of Swift 6.3.
                set: { model.chooseFolder($0) }
            )) {
                Text("All of \(card.name)")
                    .tag(CardFolder?.none)

                Divider()

                ForEach(contents.folders.prefix(20), id: \.self) { folder in
                    Text(title(of: folder))
                        .tag(Optional(folder))
                }
            }
            .fixedSize()
        }
    }

    private func title(of folder: CardFolder) -> String {
        let date = folder.lastDate?.formatted(date: .abbreviated, time: .omitted)
        return [folder.name, date].compactMap(\.self).joined(separator: ", ")
    }

    private func names(_ draft: Binding<ProjectDraft>) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 12) {
            if draft.wrappedValue.isNewProject {
                GridRow {
                    field("Client", prompt: "Optional", text: draft.client)
                    field("Project", prompt: "Such as Launch film", text: draft.project)
                }
            }

            GridRow {
                field(
                    draft.wrappedValue.kind == .audio ? "Recorder" : "Camera",
                    prompt: draft.wrappedValue.kind == .audio ? "Such as TX Boom" : "Optional",
                    text: draft.label
                )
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
                        Label(name(of: row), systemImage: "folder.fill")
                            .foregroundStyle(row.isTarget ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                            .lineLimit(1)
                            .truncationMode(.middle)

                        if !model.existingFolders.contains(row.path) || name(of: row) != row.name {
                            Text("new")
                                .foregroundStyle(.tint)
                        }

                        Spacer()

                        if row.isTarget, case let .ready(plan, _) = model.planState {
                            Text(plan.files == 1 ? "1 file goes here" : "\(plan.files.formatted()) files go here")
                                .foregroundStyle(.tint)
                        }
                    }
                    .padding(.leading, CGFloat(row.depth) * 20)
                }
            }
        }
    }

    /// The engine can give the card's folder a number.
    private func name(of row: FolderRow) -> String {
        guard
            row.isTarget,
            model.draft?.isNumbered == true,
            case let .ready(plan, _) = model.planState,
            let root = plan.roots.first
        else {
            return row.name
        }

        return URL(filePath: root).lastPathComponent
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
                if model.draft?.isNumbered == true, let root = plan.roots.first {
                    MessageRow(
                        "Another card with this name is in the project already, so this one goes in "
                            + "\(URL(filePath: root).lastPathComponent).",
                        level: .warning
                    )
                }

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
