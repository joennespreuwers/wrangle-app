import DesignSystem
import SwiftUI
import WrangleAPI

struct ClipSearchView: View {
    @Bindable private var model: ClipSearchModel

    init(model: ClipSearchModel) {
        self.model = model
    }

    var body: some View {
        Group {
            switch model.phase {
            case .idle:
                ContentUnavailableView(
                    "Find a Clip",
                    systemImage: "film.stack",
                    description: Text("Search by name to see which drives hold it, also when they aren’t connected.")
                )

            case let .found(hits) where hits.isEmpty:
                ContentUnavailableView.search(text: model.query)

            case let .found(hits):
                List(hits) { hit in
                    row(hit)
                        .padding(.vertical, 6)
                }

            case let .failed(message):
                ContentUnavailableView(
                    "The Search Failed",
                    systemImage: "exclamationmark.triangle",
                    description: Text(message)
                )
            }
        }
        .navigationTitle("Find Clips")
        .searchable(text: $model.query, prompt: "Clip name")
        .task(id: model.query) {
            await model.search()
        }
    }

    private func row(_ hit: ClipHit) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(verbatim: hit.clip.path)
                    .fontWeight(.medium)
                    .textSelection(.enabled)

                Text(hit.clip.size.byteText)
                    .foregroundStyle(.secondary)

                Spacer()

                Button("Show Offload") {
                    model.openJob(of: hit)
                }
                .buttonStyle(.link)
            }

            ForEach(hit.clip.copies, id: \.root) { copy in
                HStack {
                    Label(copy.root, systemImage: "externaldrive")

                    Text(copy.state.capitalized)
                        .foregroundStyle(copy.state == "verified" ? .green : .orange)

                    Button("Show in Finder", systemImage: "magnifyingglass") {
                        model.reveal(copy, of: hit)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
                .font(.callout)
            }
        }
    }
}
