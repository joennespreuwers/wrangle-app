import Foundation

/// Splits the bytes of a stream into lines.
struct LineBuffer {
    private var bytes = Data()

    /// Adds bytes, and returns the lines they complete, without their newline.
    mutating func append(_ data: Data) -> [Data] {
        // Only the new bytes can complete a line, so a long reply isn't searched again with every chunk.
        guard data.contains(Self.newline) else {
            bytes.append(data)
            return []
        }

        var lines = [Data]()
        var rest = data[...]
        while let end = rest.firstIndex(of: Self.newline) {
            bytes.append(rest[..<end])
            if !bytes.isEmpty {
                lines.append(bytes)
            }
            bytes = Data()
            rest = rest[rest.index(after: end)...]
        }
        bytes.append(rest)
        return lines
    }

    private static let newline = UInt8(ascii: "\n")
}
