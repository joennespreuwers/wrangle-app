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

    /// Doesn't ask the daemon, and measures outside this actor: a network drive that hangs never delays a pause.
    func refreshFreeSpace() async {
        let mounts = driveList.value.map(\.mount)
        let sizes = await Task.detached {
            Dictionary(mounts.map({ ($0, DriveSize(mount: $0)) }), uniquingKeysWith: { first, _ in first })
        }
        .value

        // Drives can have come and gone in the meantime.
        driveList.send(driveList.value.map { drive in
            guard let size = sizes[drive.mount], let available = size.available else {
                return drive
            }

            return drive.measured(capacity: size.capacity, available: available)
        })
    }

    private func removeDriveStream(id: UUID) {
        driveList.removeStream(id: id)
    }
}

private extension Drive {
    init(measuring volume: Volume) {
        let size = DriveSize(mount: volume.mount)
        self.init(
            volume: volume,
            capacity: size.capacity,
            available: size.available
        )
    }
}

private struct DriveSize {
    let capacity: Int64?
    let available: Int64?

    init(mount: String) {
        let values = try? URL(filePath: mount).resourceValues(
            forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]
        )
        self.capacity = values?.volumeTotalCapacity.map(Int64.init)
        self.available = values?.volumeAvailableCapacity.map(Int64.init)
    }
}
