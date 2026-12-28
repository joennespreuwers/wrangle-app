import DesignSystem
import SwiftUI
import WrangleAPI

struct PresetEditor: View {
    @Bindable private var model: PresetListModel

    init(model: PresetListModel) {
        self.model = model
    }

    var body: some View {
        VStack(spacing: 0) {
            if let draft = Binding(unwrapping: $model.draft) {
                PresetForm(draft: draft, model: model)
            }

            Divider()

            HStack {
                if let problem = model.draft?.problem {
                    MessageRow(problem, level: .problem)
                }

                Spacer()

                Button("Cancel", role: .cancel) {
                    model.draft = nil
                }
                .keyboardShortcut(.cancelAction)

                Button("Save") {
                    Task {
                        await model.save()
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(model.draft?.canSave != true)
            }
            .padding(16)
        }
        .frame(width: 580, height: 640)
    }
}
