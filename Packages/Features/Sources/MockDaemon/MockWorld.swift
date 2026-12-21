import Foundation
import WrangleAPI

/// Everything the mock pretends exists.
public struct MockWorld: Sendable {
    public var volumes: [Volume]
    public var presets: [String: Preset]
    public var jobs: [MockJob]

    var checks = [VerifyTask]()
    var subscribers = Set<Int32>()
    /// Starts at the time, like the real daemon, so a restarted mock never reuses a number.
    var lastSequence = UInt64(Date.now.timeIntervalSince1970 * 1_000_000)

    public init(
        volumes: [Volume] = [],
        presets: [String: Preset] = [:],
        jobs: [MockJob] = []
    ) {
        self.volumes = volumes
        self.presets = presets
        self.jobs = jobs
    }

    mutating func record(_ event: Event) -> EventEnvelope {
        lastSequence += 1
        return EventEnvelope(
            seq: lastSequence,
            time: Date.now.timeIntervalSince1970,
            event: event
        )
    }

    /// The volume that holds a path.
    func volume(holding path: String) -> Volume? {
        volumes
            .filter({ path == $0.mount || path.hasPrefix($0.mount + "/") })
            .max(by: { $0.mount.count < $1.mount.count })
    }

    public static var demo: Self {
        Self(
            volumes: [
                Volume(
                    mount: "/",
                    label: "Macintosh HD",
                    uuid: "0A81F3B1",
                    fs: .apfs
                ),
                Volume(
                    mount: "/Volumes/A004",
                    label: "A004",
                    uuid: "5C1D-9A02",
                    fs: .exfat
                ),
                Volume(
                    mount: "/Volumes/Untitled",
                    label: "Untitled",
                    uuid: "77F0-12BC",
                    fs: .exfat
                ),
                Volume(
                    mount: "/Volumes/SHUTTLE_1",
                    label: "SHUTTLE_1",
                    uuid: "AAAA-1111",
                    fs: .exfat
                ),
                Volume(
                    mount: "/Volumes/RAID_01",
                    label: "RAID_01",
                    uuid: "BBBB-2222",
                    fs: .apfs
                ),
                Volume(
                    mount: "/Volumes/FLAKY_SSD",
                    label: "FLAKY_SSD",
                    uuid: "CCCC-3333",
                    fs: .exfat
                )
            ],
            presets: [
                "Feature": Preset(
                    name: "Feature",
                    color: "#e8590c",
                    path: "{production}/{date:%Y%m%d}/{shootday:02}/{camera}",
                    destinations: [
                        .volume(VolumeDest(volume: "SHUTTLE_1")),
                        .volume(VolumeDest(volume: "RAID_01", path: "Offloads"))
                    ],
                    mode: "source+dest",
                    hash: ["xxh64", "md5"],
                    copies: 2,
                    cardPattern: #"^[A-Z][0-9]+$"#,
                    tokens: ["production": "Nightshoot", "shootday": "3", "camera": "A"]
                )
            ],
            jobs: [
                .finished(
                    id: "20261220-181502-5e21",
                    card: "A003",
                    destinations: ["/Volumes/SHUTTLE_1/A003", "/Volumes/RAID_01/A003"],
                    age: 68_000
                ),
                .finished(
                    id: "20261220-162210-19cc",
                    card: "B002",
                    destinations: ["/Volumes/SHUTTLE_1/B002"],
                    age: 75_000
                )
            ]
        )
    }
}
