import Foundation

public extension BinaryInteger {
    /// Decimal units, like the Finder and the labels on drives.
    var byteText: String {
        Int64(clamping: self).formatted(.byteCount(style: .file))
    }
}

public extension Double {
    /// A speed in bytes per second.
    var speedText: String {
        "\(Int64(self).byteText)/s"
    }

    /// A duration in seconds, such as "4 min, 10 sec".
    var durationText: String {
        Duration.seconds(self.rounded()).formatted(
            .units(
                allowed: [.hours, .minutes, .seconds],
                width: .abbreviated,
                maximumUnitCount: 2
            )
        )
    }
}
