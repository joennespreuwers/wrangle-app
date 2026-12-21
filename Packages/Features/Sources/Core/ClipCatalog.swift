import WrangleAPI

public protocol ClipCatalog: Sendable {
    /// Finds a clip in every job ever run.
    func clips(matching query: String) async throws -> [CatalogueHit]
}
