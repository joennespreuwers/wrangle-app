import DesignSystem
import SwiftUI
import WrangleAPI

struct OptionsPanel: View {
    @State private var isExpanded = false

    @Bindable private var model: OffloadModel

    init(model: OffloadModel) {
        self.model = model
    }

    var body: some View {
        Panel("Options") {
            VStack(alignment: .leading, spacing: 14) {
                Form {
                    presetPicker

                    modePicker

                    if isExpanded {
                        MoreOptions(model: model)
                    }
                }
                .formStyle(.columns)

                Button(isExpanded ? "Fewer Options" : "More Options") {
                    isExpanded.toggle()
                }
                .buttonStyle(.link)
            }
        }
    }

    private var presetPicker: some View {
        Picker("Preset", selection: $model.draft.presetName) {
            Text("None")
                .tag(String?.none)

            ForEach(model.presets, id: \.name) { preset in
                Text(preset.displayName ?? preset.name)
                    .tag(Optional(preset.name))
            }
        }
        .fixedSize()
    }

    private var modePicker: some View {
        Picker("Verify", selection: $model.draft.mode) {
            Text(model.preset?.mode == nil ? "Default (copies and card)" : "From preset")
                .tag(VerifyMode?.none)

            Divider()

            ForEach(VerifyMode.choices, id: \.self) { mode in
                Text(mode.title)
                    .tag(Optional(mode))
            }
        }
        .fixedSize()
        .help(model.draft.mode?.explanation ?? VerifyMode.sourceDest.explanation)
    }
}
