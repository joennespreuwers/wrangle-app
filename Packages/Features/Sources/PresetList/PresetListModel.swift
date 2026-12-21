import Core
import Foundation
import Observation
import WrangleAPI

@Observable
@MainActor
final class PresetListModel {
    /// The preset that's being edited, in a sheet.
    var draft: PresetDraft?
    var errorMessage: String?
    /// The preset that's about to be deleted, until the user confirms.
    var deletionCandidate: String?

    private(set) var presets = [PresetInfo]()
    private(set) var drives = [Drive]()

    private let presetStore: PresetStore
    private let driveStore: DriveStore

    nonisolated init(presetStore: PresetStore, driveStore: DriveStore) {
        self.presetStore = presetStore
        self.driveStore = driveStore
    }

    func followPresets() async {
        for await newPresets in await presetStore.presets() {
            presets = newPresets
        }
    }

    func followDrives() async {
        for await newDrives in await driveStore.drives() {
            drives = newDrives
        }
    }

    // MARK: - Intents

    func create() {
        draft = PresetDraft()
    }

    func edit(_ name: String) async {
        do {
            draft = try await PresetDraft(name: name, preset: presetStore.preset(named: name))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func save() async {
        guard let draft, draft.canSave else {
            return
        }

        let name = draft.trimmedName
        guard name == draft.originalName || !presets.contains(where: { $0.name == name }) else {
            self.draft?.problem = "There’s already a preset called “\(name)”."
            return
        }

        do {
            try await presetStore.save(draft.preset, named: name)
            // Only when the new one is saved: a failure never loses the preset.
            if let originalName = draft.originalName, originalName != name {
                try await presetStore.deletePreset(named: originalName)
            }
            self.draft = nil
        } catch {
            self.draft?.problem = error.localizedDescription
        }
    }

    func delete(_ name: String) async {
        do {
            try await presetStore.deletePreset(named: name)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Names the drive instead of its mount path, because the path changes when two drives have the same name.
    func addDestination(_ url: URL) {
        let path = url.standardizedFileURL.path(percentEncoded: false)
        let trimmedPath = path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
        let drive = drives.first { drive in
            !drive.isStartupDisk && (trimmedPath == drive.mount || trimmedPath.hasPrefix("\(drive.mount)/"))
        }

        let destination: PresetDest = if let drive, let label = drive.label {
            .volume(
                VolumeDest(
                    volume: label,
                    path: trimmedPath == drive.mount ? nil : String(trimmedPath.dropFirst(drive.mount.count + 1))
                )
            )
        } else {
            .path(trimmedPath)
        }
        guard draft?.preset.destinations.contains(destination) == false else {
            return
        }

        draft?.preset.destinations.append(destination)
    }
}
