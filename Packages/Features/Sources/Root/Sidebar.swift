import Core
import DesignSystem
import SwiftUI

struct Sidebar: View {
    private let jobs: [Job]

    @Binding private var selection: SidebarItem?

    init(selection: Binding<SidebarItem?>, jobs: [Job]) {
        self._selection = selection
        self.jobs = jobs
    }

    var body: some View {
        let lookalikes = jobs.lookalikes
        List(selection: $selection) {
            Section {
                Label("New Offload", systemImage: "plus.circle")
                    .tag(SidebarItem.offload)

                Label("Check a Copy", systemImage: "checkmark.seal")
                    .tag(SidebarItem.folderCheck)

                Label("Find Clips", systemImage: "film.stack")
                    .tag(SidebarItem.clipSearch)

                Label("Presets", systemImage: "slider.horizontal.3")
                    .tag(SidebarItem.presetList)
            }

            if !activeJobs.isEmpty {
                Section("In Progress") {
                    ForEach(activeJobs) { job in
                        JobRow(job: job, showsSeconds: lookalikes.contains(job.id))
                            .tag(SidebarItem.job(job.id))
                    }
                }
            }

            if !otherJobs.isEmpty {
                Section("Offloads") {
                    ForEach(otherJobs) { job in
                        JobRow(job: job, showsSeconds: lookalikes.contains(job.id))
                            .tag(SidebarItem.job(job.id))
                    }
                }
            }
        }
    }

    private var activeJobs: [Job] {
        jobs.filter(\.isActive)
    }

    private var otherJobs: [Job] {
        jobs.filter({ !$0.isActive })
    }
}

private struct JobRow: View {
    private let job: Job
    private let showsSeconds: Bool

    init(job: Job, showsSeconds: Bool) {
        self.job = job
        self.showsSeconds = showsSeconds
    }

    var body: some View {
        HStack {
            JobBadge(job: job)

            VStack(alignment: .leading, spacing: 2) {
                Text(job.title)

                if let progress = job.progress, job.isActive, progress.totalBytes > 0 {
                    ProgressView(value: min(Double(progress.doneBytes) / Double(progress.totalBytes), 1))
                        .controlSize(.small)
                        .accessibilityLabel(progress.stage.title)
                } else {
                    Text(details)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var details: String {
        if job.isActive {
            return job.stage?.title ?? job.state.title
        }

        let date = job.createdAt?.formatted(date: .abbreviated, time: showsSeconds ? .standard : .shortened)
        let state = job.state == .finished ? nil : job.state.title
        return [state, date].compactMap(\.self).joined(separator: ", ")
    }
}
