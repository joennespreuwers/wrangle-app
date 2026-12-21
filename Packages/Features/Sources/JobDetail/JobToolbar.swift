import Core
import SwiftUI

struct JobToolbar: ToolbarContent {
    private let job: Job
    private let model: JobDetailModel

    init(job: Job, model: JobDetailModel) {
        self.job = job
        self.model = model
    }

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if job.canPause {
                Button("Pause", systemImage: "pause.fill") {
                    Task {
                        await model.pause()
                    }
                }
                .help("Pause at the next safe point")
                .disabled(model.isBusy)
            }

            if job.canResume {
                Button("Resume", systemImage: "play.fill") {
                    Task {
                        await model.resume()
                    }
                }
                .help("Continue without copying verified files again")
                .disabled(model.isBusy)

                Button("Resume From Another Location…", systemImage: "externaldrive.badge.questionmark") {
                    model.startRelocation()
                }
                .help("Resume when the card or a drive is mounted somewhere else now")
                .disabled(model.isBusy)
            }

            if job.canCancel {
                Button("Cancel Offload…", systemImage: "xmark") {
                    model.isConfirmingCancel = true
                }
                .help("Stop for good")
                .disabled(model.isBusy)
            }
        }
    }
}
