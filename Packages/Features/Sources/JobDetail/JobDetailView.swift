import Core
import DesignSystem
import SwiftUI

struct JobDetailView: View {
    @Bindable private var model: JobDetailModel

    init(model: JobDetailModel) {
        self.model = model
    }

    var body: some View {
        content
            .errorAlert("The Engine Refused", message: $model.errorMessage)
            .confirmationDialog(
                "Cancel this offload?",
                isPresented: $model.isConfirmingCancel,
                actions: {
                    Button("Cancel Offload", role: .destructive) {
                        Task {
                            await model.cancel()
                        }
                    }

                    Button("Keep Going", role: .cancel) {}
                },
                message: {
                    Text("It can’t be resumed. Files that were copied stay on the drives. To continue later, pause it.")
                }
            )
            .sheet(item: $model.relocation) { _ in
                RelocationView(model: model)
            }
            .task {
                await model.follow()
            }
            .task(id: model.job?.isActive) {
                await model.loadReport()
            }
    }

    @ViewBuilder
    private var content: some View {
        if let job = model.job {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    JobHeader(job: job)

                    VerdictBanner(job: job)

                    if job.isActive {
                        ProgressPanel(job: job)
                    }

                    ProblemsPanel(job: job)

                    if let report = job.report, !job.isActive {
                        DestinationsPanel(report: report, model: model)

                        FilesPanel(files: report.files)
                    }

                    if !job.reportsWritten.isEmpty, !job.isActive {
                        ReportsPanel(reports: job.reportsWritten, model: model)
                    }
                }
                .padding(24)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle(job.title)
            .toolbar {
                JobToolbar(job: job, model: model)
            }
        } else {
            ContentUnavailableView(
                "Offload Not Found",
                systemImage: "questionmark.folder",
                description: Text("The engine doesn’t know this offload.")
            )
        }
    }
}
