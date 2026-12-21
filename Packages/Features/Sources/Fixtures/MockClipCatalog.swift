#if DEBUG
import Core
import WrangleAPI

public struct MockClipCatalog: ClipCatalog {
    private let hits: [CatalogueHit]
    private let delay: Duration
    private let error: EngineError?

    public init(
        hits: [CatalogueHit] = .mocks,
        delay: Duration = .zero,
        error: EngineError? = nil
    ) {
        self.hits = hits
        self.delay = delay
        self.error = error
    }

    public func clips(matching query: String) async throws -> [CatalogueHit] {
        try await Task.sleep(for: delay)

        if let error {
            throw error
        }

        return hits.filter({ $0.path.localizedCaseInsensitiveContains(query) })
    }
}
#endif
