import SwiftUI

struct RootView: View {
    @Bindable private var model: RootModel

    init(model: RootModel) {
        self.model = model
    }

    var body: some View {
        NavigationSplitView(
            sidebar: {
                Sidebar(selection: $model.selection, jobs: model.jobs)
                    .navigationSplitViewColumnWidth(min: 200, ideal: 240)
            },
            detail: {
                detail
                    .frame(
                        minWidth: 620,
                        maxWidth: .infinity,
                        maxHeight: .infinity
                    )
                    .safeAreaInset(edge: .top, spacing: 0) {
                        EngineBanner(state: model.engineState) {
                            Task {
                                await model.reconnect()
                            }
                        }
                    }
            }
        )
        .onAppear(perform: model.start)
    }

    @ViewBuilder
    private var detail: some View {
        switch model.selection {
        case .offload, nil:
            model.offload.makeView()

        case .folderCheck:
            model.folderCheck.makeView()

        case .clipSearch:
            model.clipSearch.makeView()

        case .presetList:
            model.presetList.makeView()

        case .job:
            model.jobDetail?.makeView()
        }
    }
}
