import Core
import DesignSystem
import SwiftUI

/// The project of the day, and what's in it so far.
struct ProjectSection: View {
    private let model: MenuBarModel
    private let project: Project
    private let onOpenJob: (Job.ID) -> Void

    init(
        model: MenuBarModel,
        project: Project,
        onOpenJob: @escaping (Job.ID) -> Void
    ) {
        self.model = model
        self.project = project
        self.onOpenJob = onOpenJob
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(project.name, systemImage: "folder.fill")
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(project.folder)
                    .accessibilityAddTraits(.isHeader)

                Spacer()

                projectMenu
            }

            if model.projectJobs.isEmpty {
                Text("Nothing added yet.")
                    .foregroundStyle(.secondary)
            }

            ForEach(model.projectJobs.prefix(6)) { job in
                row(job)
            }

            if model.projectJobs.count > 6 {
                Text("And \(model.projectJobs.count - 6) more")
                    .foregroundStyle(.secondary)
            }

            BackupSection(model: model)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: model.backupKey) {
            await model.checkBackup()
        }
        .task(id: model.projectJobs.map(\.id)) {
            await model.loadProjectReports()
        }
    }

    private var projectMenu: some View {
        Menu("Project") {
            Button("Show in Finder", action: model.revealProject)
                .disabled(model.workingDrive == nil)

            Divider()

            ForEach(model.earlierProjects) { earlier in
                Button("Switch to \(earlier.name)") {
                    model.open(earlier)
                }
            }

            Button("Open Project…") {
                Task {
                    await model.openProject()
                }
            }

            Button("New Project…", action: model.startNewProject)
                .disabled(model.card == nil || model.workingDrive == nil)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .foregroundStyle(.secondary)
    }

    private func row(_ job: Job) -> some View {
        Button {
            onOpenJob(job.id)
        } label: {
            HStack {
                JobBadge(job: job)

                Text(name(of: job))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer()

                Text(detail(of: job))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// "audio › TX Boom › Deity_20261228"
    private func name(of job: Job) -> String {
        guard let root = model.roots(of: job).first, let path = project.path(of: root) else {
            return job.title
        }

        let name = path.joined(separator: " › ")
        guard let source = job.source, project.path(of: source) != nil else {
            return name
        }

        return "Backup of \(name)"
    }

    private func detail(of job: Job) -> String {
        if job.isActive {
            guard let progress = job.progress, progress.totalBytes > 0 else {
                return job.state.title
            }

            let share = min(Double(progress.doneBytes) / Double(progress.totalBytes), 1)
            return "\(progress.stage.title) \(share.formatted(.percent.precision(.fractionLength(0))))"
        }

        guard job.state == .finished else {
            return job.state.title
        }

        let isToday = job.createdAt.map(Calendar.current.isDateInToday) ?? false
        let date = job.createdAt?.formatted(date: isToday ? .omitted : .abbreviated, time: .shortened)
        let outcome = job.outcome == .verified ? "Verified" : "Not complete"
        return [outcome, date].compactMap(\.self).joined(separator: ", ")
    }
}
