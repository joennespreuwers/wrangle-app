import DesignSystem
import SwiftUI
import WrangleAPI

struct PresetListView: View {
    @Bindable private var model: PresetListModel

    init(model: PresetListModel) {
        self.model = model
    }

    var body: some View {
        content
            .navigationTitle("Presets")
            .toolbar {
                Button(
                    "New Preset",
                    systemImage: "plus",
                    action: model.create
                )
                .help("Make a preset")
            }
            .sheet(item: $model.draft) { _ in
                PresetEditor(model: model)
            }
            .confirmationDialog(
                "Delete “\(model.deletionCandidate ?? "")”?",
                isPresented: Binding(
                    get: { model.deletionCandidate != nil },
                    set: { isPresented in
                        if !isPresented {
                            model.deletionCandidate = nil
                        }
                    }
                ),
                presenting: model.deletionCandidate,
                actions: { name in
                    Button("Delete", role: .destructive) {
                        Task {
                            await model.delete(name)
                        }
                    }
                },
                message: { _ in
                    Text("Offloads that used it aren’t affected.")
                }
            )
            .errorAlert("The Preset Can’t Be Used", message: $model.errorMessage)
            .task {
                await model.followPresets()
            }
            .task {
                await model.followDrives()
            }
    }

    @ViewBuilder
    private var content: some View {
        if model.presets.isEmpty {
            ContentUnavailableView(
                label: {
                    Label("No Presets", systemImage: "slider.horizontal.3")
                },
                description: {
                    Text(
                        "A preset remembers drives, folder names and options, so every card of a job goes the same way."
                    )
                },
                actions: {
                    Button("New Preset", action: model.create)
                }
            )
        } else {
            List(model.presets, id: \.name) { preset in
                row(preset)
                    .padding(.vertical, 4)
            }
        }
    }

    private func row(_ preset: PresetInfo) -> some View {
        HStack {
            Circle()
                .fill(preset.color.flatMap(Color.init(hex:)) ?? .secondary)
                .frame(width: 12, height: 12)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(preset.displayName ?? preset.name)
                    .fontWeight(.medium)

                if let error = preset.error {
                    Text(error)
                        .font(.callout)
                        .foregroundStyle(.red)
                }
            }

            Spacer()

            Button("Edit…") {
                Task {
                    await model.edit(preset.name)
                }
            }

            Button("Delete…", systemImage: "trash") {
                model.deletionCandidate = preset.name
            }
            .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
    }
}
