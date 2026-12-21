import WrangleAPI

public protocol PresetStore: Sendable {
    /// Starts with the saved presets, and continues with every change.
    func presets() async -> AsyncStream<[PresetInfo]>
    func preset(named name: String) async throws -> Preset
    func save(_ preset: Preset, named name: String) async throws
    func deletePreset(named name: String) async throws
}
