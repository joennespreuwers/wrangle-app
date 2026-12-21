import Core
import Foundation

extension Engine: EngineMonitor {
    func engineStates() -> AsyncStream<EngineState> {
        engineState.makeStream { [weak self] id in
            Task {
                await self?.removeEngineStateStream(id: id)
            }
        }
    }

    func reconnect() {
        retryNow()
    }

    private func removeEngineStateStream(id: UUID) {
        engineState.removeStream(id: id)
    }
}
