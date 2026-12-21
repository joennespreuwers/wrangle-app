#if DEBUG
import Core
import Fixtures
import SwiftUI

public extension ClipSearchFeature.Factory {
    static func preview(
        clipCatalog: ClipCatalog = MockClipCatalog(),
        fileViewer: FileViewer = MockFileViewer()
    ) -> Self {
        Self(clipCatalog: clipCatalog, fileViewer: fileViewer)
    }
}

#Preview("Results") {
    @Previewable @State var clipSearch = ClipSearchFeature.Factory.preview().make(onOpenJob: { _ in })

    clipSearch.makeView()
        .onAppear(perform: { clipSearch.model.query = "A003" })
}

#Preview("Nothing found") {
    @Previewable @State var clipSearch = ClipSearchFeature.Factory
        .preview(clipCatalog: MockClipCatalog(hits: []))
        .make(onOpenJob: { _ in })

    clipSearch.makeView()
        .onAppear(perform: { clipSearch.model.query = "Z999" })
}

#Preview("Not connected") {
    @Previewable @State var clipSearch = ClipSearchFeature.Factory
        .preview(clipCatalog: MockClipCatalog(error: .notConnected))
        .make(onOpenJob: { _ in })

    clipSearch.makeView()
        .onAppear(perform: { clipSearch.model.query = "A003" })
}
#endif
