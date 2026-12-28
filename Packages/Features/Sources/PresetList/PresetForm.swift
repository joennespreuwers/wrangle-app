import DesignSystem
import SwiftUI
import WrangleAPI

struct PresetForm: View {
    private let model: PresetListModel

    @State private var isChoosingFolder = false

    @Binding private var draft: PresetDraft

    init(draft: Binding<PresetDraft>, model: PresetListModel) {
        self._draft = draft
        self.model = model
    }

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $draft.name)

                ColorPicker(
                    "Color",
                    selection: color,
                    supportsOpacity: false
                )
            }

            destinations

            naming

            tokens

            rules

            verification
        }
        .formStyle(.grouped)
        .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
            if let url = try? result.get() {
                model.addDestination(url)
            }
        }
    }

    private var color: Binding<Color> {
        Binding(
            get: { draft.preset.color.flatMap(Color.init(hex:)) ?? .gray },
            set: { draft.preset.color = $0.hex }
        )
    }

    // MARK: - Sections

    private var destinations: some View {
        Section("Copy To") {
            ForEach(Array(draft.preset.destinations.enumerated()), id: \.offset) { index, destination in
                HStack {
                    Label(destination.title, systemImage: "externaldrive")

                    Spacer()

                    Button("Remove Destination", systemImage: "minus.circle") {
                        draft.preset.destinations.remove(at: index)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
            }

            Menu("Add Destination") {
                ForEach(model.drives.filter({ !$0.isStartupDisk })) { drive in
                    Button(drive.name) {
                        model.addDestination(URL(filePath: drive.mount, directoryHint: .isDirectory))
                    }
                }

                Divider()

                Button("Other Folder…") {
                    isChoosingFolder = true
                }
            }
            .fixedSize()
        }
    }

    private var naming: some View {
        Section(
            content: {
                TextField(
                    "Folder on each drive",
                    text: $draft.preset.path.orEmpty,
                    prompt: Text(verbatim: "{production}/{date:%Y%m%d}/{shootday:02}/{camera}")
                )

                TextField(
                    "Card names look like",
                    text: $draft.preset.cardPattern.orEmpty,
                    prompt: Text(verbatim: #"^[A-Z][0-9]+$"#)
                )
                .help("A regular expression. A card with another name gets a warning.")
            },
            header: {
                Text("Names")
            },
            footer: {
                Text(
                    """
                    Built-in tokens: date, source_name, card_label, reel, camera, machine, operator and dest_name. Any \
                    other token is one of yours.
                    """
                )
                .foregroundStyle(.secondary)
            }
        )
    }

    private var tokens: some View {
        Section("Tokens") {
            ForEach($draft.tokens) { $token in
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
                        draft.tokens.removeAll(where: { $0.id == token.id })
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
            }

            Button("Add Token") {
                draft.tokens.append(PresetDraft.Token())
            }
        }
    }

    private var rules: some View {
        Section("Camera by Card Name") {
            ForEach($draft.rules) { $rule in
                HStack {
                    TextField(
                        "Pattern",
                        text: $rule.pattern,
                        prompt: Text(verbatim: #"^A[0-9]+"#)
                    )
                    .labelsHidden()

                    TextField(
                        "Camera",
                        text: $rule.camera,
                        prompt: Text("Camera")
                    )
                    .labelsHidden()

                    Button("Remove Rule", systemImage: "minus.circle") {
                        draft.rules.removeAll(where: { $0.id == rule.id })
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
            }

            Button("Add Rule") {
                draft.rules.append(PresetDraft.Rule())
            }
        }
    }

    private var verification: some View {
        Section("Verification") {
            Picker("Verify", selection: $draft.preset.mode) {
                Text("Default (copies and card)")
                    .tag(String?.none)

                Text(VerifyMode.sourceDest.title)
                    .tag(Optional("source+dest"))

                Text(VerifyMode.dest.title)
                    .tag(Optional("dest"))

                Text(VerifyMode.inline.title)
                    .tag(Optional("inline"))
            }

            Picker("Copies needed", selection: $draft.preset.copies) {
                Text("From Settings")
                    .tag(Int?.none)

                ForEach(1 ..< 6) { count in
                    Text(count, format: .number)
                        .tag(Optional(count))
                }
            }

            Picker("If the folder exists", selection: $draft.preset.existing) {
                Text("Default (add missing files)")
                    .tag(String?.none)

                ForEach(ExistingFolder.choices, id: \.self) { choice in
                    Text(choice.title)
                        .tag(Optional(choice.rawValue))
                }
            }

            hashes

            Toggle("Also write an MHL 1.1 file", isOn: $draft.preset.legacyMhl.orFalse)
        }
    }

    private var hashes: some View {
        LabeledContent("Hashes") {
            HStack {
                ForEach(HashAlgo.choices, id: \.self) { hash in
                    Toggle(hash.title, isOn: isUsing(hash))
                }
            }
            .toggleStyle(.button)
            .controlSize(.small)
        }
    }

    private func isUsing(_ hash: HashAlgo) -> Binding<Bool> {
        Binding(
            get: { draft.preset.hash?.contains(hash.rawValue) == true },
            set: { isOn in
                var names = Set(draft.preset.hash ?? [])
                if isOn {
                    names.insert(hash.rawValue)
                } else {
                    names.remove(hash.rawValue)
                }
                // The first one verifies the copies, so the order has to be stable.
                let ordered = HashAlgo.choices.map(\.rawValue).filter(names.contains)
                draft.preset.hash = ordered.isEmpty ? nil : ordered
            }
        )
    }
}

// MARK: - Bindings

private extension Binding<String?> {
    /// An empty field means that the preset doesn't set it.
    var orEmpty: Binding<String> {
        Binding<String>(
            get: { wrappedValue ?? "" },
            set: { wrappedValue = $0.isEmpty ? nil : $0 }
        )
    }
}

private extension Binding<Bool?> {
    var orFalse: Binding<Bool> {
        Binding<Bool>(
            get: { wrappedValue ?? false },
            set: { wrappedValue = $0 ? true : nil }
        )
    }
}
