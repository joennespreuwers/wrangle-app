import Core
import Foundation
import WrangleAPI

extension Engine: PresetStore {
    func presets() -> AsyncStream<[PresetInfo]> {
        presetList.makeStream { [weak self] id in
            Task {
                await self?.removePresetStream(id: id)
            }
        }
    }

    func preset(named name: String) async throws -> Preset {
        try await call(Methods.presetGet, PresetName(name: name))
    }

    func save(_ preset: Preset, named name: String) async throws {
        _ = try await call(Methods.presetSave, PresetSave(name: name, preset: preset))
        try await reloadPresets()
    }

    func deletePreset(named name: String) async throws {
        _ = try await call(Methods.presetDelete, PresetName(name: name))
        try await reloadPresets()
    }

    func reloadPresets() async throws {
        let list = try await call(Methods.presetList, Empty())
        presetList.send(list)
    }

    private func removePresetStream(id: UUID) {
        presetList.removeStream(id: id)
    }
}
