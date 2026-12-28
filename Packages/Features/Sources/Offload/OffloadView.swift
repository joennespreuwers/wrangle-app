import DesignSystem
import SwiftUI

struct OffloadView: View {
    @Bindable private var model: OffloadModel

    init(model: OffloadModel) {
        self.model = model
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top, spacing: 16) {
                    SourcePanel(model: model)

                    Image(systemName: "arrow.right")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                        .padding(.top, 72)
                        .accessibilityHidden(true)

                    DestinationsPanel(model: model)
                }

                OptionsPanel(model: model)

                PlanPanel(model: model)
            }
            .padding(24)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            StartBar(model: model)
        }
        .navigationTitle("New Offload")
        .errorAlert("The Offload Didn’t Start", message: $model.errorMessage)
        .task {
            await model.followDrives()
        }
        .task {
            await model.followFreeSpace()
        }
        .task {
            await model.followPresets()
        }
        .task(id: model.draft.presetName) {
            await model.loadPreset()
        }
        .task(id: model.planKey) {
            await model.plan()
        }
    }
}
