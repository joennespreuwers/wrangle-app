#if DEBUG
import Core
import WrangleAPI

/// Keeps presets in memory.
public actor MockPresetStore: PresetStore {
    private var values: [String: Preset]
    private var continuations = [AsyncStream<[PresetInfo]>.Continuation]()

    private let changeError: EngineError?

    public init(presets: [String: Preset] = ["Feature": .mock], changeError: EngineError? = nil) {
        self.values = presets
        self.changeError = changeError
    }

    public func presets() -> AsyncStream<[PresetInfo]> {
        let (stream, continuation) = AsyncStream.makeStream(of: [PresetInfo].self)
        continuation.yield(infos)
        continuations.append(continuation)
        return stream
    }

    public func preset(named name: String) throws -> Preset {
        guard let preset = values[name] else {
            throw EngineError.refused(code: -32_001, message: "no preset named \(name)")
        }

        return preset
    }

    public func save(_ preset: Preset, named name: String) throws {
        try change { values in
            values[name] = preset
        }
    }

    public func deletePreset(named name: String) throws {
        try change { values in
            values[name] = nil
        }
    }

    private var infos: [PresetInfo] {
        values.sorted(by: { $0.key < $1.key }).map { name, preset in
            PresetInfo(
                name: name,
                displayName: preset.name,
                color: preset.color
            )
        }
    }

    private func change(_ update: (inout [String: Preset]) -> Void) throws {
        if let changeError {
            throw changeError
        }

        update(&values)
        for continuation in continuations {
            continuation.yield(infos)
        }
    }
}
#endif
