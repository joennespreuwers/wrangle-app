import Core
import WrangleAPI

extension Engine: ClipCatalog {
    func clips(matching query: String) async throws -> [CatalogueHit] {
        try await callSeparately(Methods.catalogSearch, SearchParams(query: query, limit: 200))
    }
}
