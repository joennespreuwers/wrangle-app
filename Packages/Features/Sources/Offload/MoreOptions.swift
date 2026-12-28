import DesignSystem
import SwiftUI
import WrangleAPI

struct MoreOptions: View {
    @Bindable private var model: OffloadModel

    init(model: OffloadModel) {
        self.model = model
    }

    var body: some View {
        Group {
            copiesPicker

            LabeledContent("Hashes") {
                hashMenu
            }

            existingPicker

            TextField(
                "Folder on each drive",
                text: $model.draft.folder,
                prompt: Text(verbatim: model.preset?.path ?? "{date:%Y%m%d}/{camera}")
            )
            .frame(maxWidth: 520)

            DatePicker(
                "Shoot day",
                selection: $model.draft.shootDate,
                displayedComponents: .date
            )

            tokens

            TextField(
                "Sign-off for unknown drives",
                text: $model.draft.signOff,
                prompt: Text("Initials")
            )
            .frame(maxWidth: 280)
            .help(
                """
                Some USB bridges and RAID boxes don’t say which drive they are, so their copies don’t count. Your \
                initials confirm that you checked that they’re separate, and go in the report.
                """
            )

            Toggle("Also write an MHL 1.1 file", isOn: $model.draft.usesLegacyMHL)
        }
        .textFieldStyle(.roundedBorder)
    }

    private var copiesPicker: some View {
        Picker("Copies needed", selection: $model.draft.copies) {
            Text(model.preset?.copies == nil ? "Default (\(model.defaultCopies))" : "From preset")
                .tag(Int?.none)

            Divider()

            ForEach(1 ..< 6) { count in
                Text(count, format: .number)
                    .tag(Optional(count))
            }
        }
        .fixedSize()
        .help("How many verified copies on separate drives make the card safe to format")
    }

    private var hashMenu: some View {
        Menu(hashSummary) {
            ForEach(HashAlgo.choices, id: \.self) { hash in
                Toggle(
                    hash.title,
                    isOn: Binding(
                        get: { model.draft.hashes.contains(hash) },
                        set: { isOn in
                            if isOn {
                                model.draft.hashes.insert(hash)
                            } else {
                                model.draft.hashes.remove(hash)
                            }
                        }
                    )
                )
            }
        }
        .fixedSize()
    }

    private var hashSummary: String {
        if model.draft.hashes.isEmpty {
            model.preset?.hash == nil ? "Default (xxHash64)" : "From preset"
        } else {
            HashAlgo.choices.filter(model.draft.hashes.contains).map(\.title).joined(separator: ", ")
        }
    }

    private var existingPicker: some View {
        Picker("If the folder exists", selection: $model.draft.existing) {
            Text(model.preset?.existing == nil ? "Default (add missing files)" : "From preset")
                .tag(ExistingFolder?.none)

            Divider()

            ForEach(ExistingFolder.choices, id: \.self) { choice in
                Text(choice.title)
                    .tag(Optional(choice))
            }
        }
        .fixedSize()
    }

    private var tokens: some View {
        LabeledContent("Tokens") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach($model.draft.tokens) { $token in
                    HStack {
                        TextField(
                            "Name",
                            text: $token.name,
                            prompt: Text(verbatim: "production")
                        )
                        .labelsHidden()

                        TextField(
                            "Value",
                            text: $token.value,
                            prompt: Text("Value")
                        )
                        .labelsHidden()

                        Button("Remove Token", systemImage: "minus.circle") {
                            model.removeToken(id: token.id)
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                    }
                    .frame(maxWidth: 340)
                }

                Button("Add Token", action: model.addToken)
            }
        }
    }
}
