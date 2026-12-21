import Core
import Foundation
import WrangleAPI

extension Engine: DriveStore {
    func drives() -> AsyncStream<[Drive]> {
        driveList.makeStream { [weak self] id in
            Task {
                await self?.removeDriveStream(id: id)
            }
        }
    }

    func reloadDrives() async throws {
        let volumes = try await call(Methods.volumeList, Empty())
        driveList.send(volumes.map(Drive.init(measuring:)))
    }

    private func removeDriveStream(id: UUID) {
        driveList.removeStream(id: id)
    }
}

private extension Drive {
    init(measuring volume: Volume) {
        let values = try? URL(filePath: volume.mount).resourceValues(
            forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]
        )
        self.init(
            volume: volume,
            capacity: values?.volumeTotalCapacity.map(Int64.init),
            available: values?.volumeAvailableCapacity.map(Int64.init)
        )
    }
}
