import WrangleAPI

public extension JobState {
    var title: String {
        switch self {
        case .preparing:
            "Preparing"

        case .running:
            "Running"

        case .pausing:
            "Pausing"

        case .paused:
            "Paused"

        case .refused:
            "Not Started"

        case .finished:
            "Finished"

        case .cancelled:
            "Cancelled"

        case .error:
            "Stopped by an Error"

        case let .unrecognized(name):
            name.capitalized
        }
    }
}

public extension Stage {
    var title: String {
        switch self {
        case .scan:
            "Scan"

        case .preflight:
            "Check"

        case .copy:
            "Copy"

        case .verify:
            "Verify"

        case .done:
            "Done"

        case let .unrecognized(name):
            name.capitalized
        }
    }
}

public extension Outcome {
    var title: String {
        switch self {
        case .verified:
            "Verified"

        case .copiedUnverified:
            "Copied, Not Verified"

        case .partial:
            "Partial"

        case .paused:
            "Paused"

        case .cancelled:
            "Cancelled"

        case .failed:
            "Failed"

        case let .unrecognized(name):
            name.capitalized
        }
    }
}

public extension VerifyMode {
    static let choices = [Self.sourceDest, .dest, .inline]

    var title: String {
        switch self {
        case .sourceDest:
            "Copies and card"

        case .dest:
            "Copies only"

        case .inline:
            "None (fastest)"

        case let .unrecognized(name):
            name
        }
    }

    var explanation: String {
        switch self {
        case .sourceDest:
            "Reads every copy back from the drive, and the card a second time."

        case .dest:
            "Reads every copy back from the drive."

        case .inline:
            "Doesn’t read anything back. The card will never be safe to format."

        case .unrecognized:
            ""
        }
    }
}

public extension HashAlgo {
    static let choices = [Self.xxh64, .xxh3, .xxh128, .md5, .sha1, .sha256, .c4]

    var title: String {
        switch self {
        case .xxh64:
            "xxHash64"

        case .xxh3:
            "XXH3"

        case .xxh128:
            "XXH128"

        case .md5:
            "MD5"

        case .sha1:
            "SHA-1"

        case .sha256:
            "SHA-256"

        case .c4:
            "C4"

        case let .unrecognized(name):
            name
        }
    }
}

public extension ExistingFolder {
    static let choices = [Self.merge, .suffix, .fail]

    var title: String {
        switch self {
        case .merge:
            "Add missing files"

        case .suffix:
            "Copy to a new folder"

        case .fail:
            "Don’t copy"

        case let .unrecognized(name):
            name
        }
    }
}

public extension ReportFormat {
    static let choices = [Self.txt, .csv, .json]

    var title: String {
        rawValue.uppercased()
    }
}

public extension PresetDest {
    /// The path, or the drive by name.
    var title: String {
        switch self {
        case let .path(path):
            path

        case let .volume(volume):
            [volume.volume ?? volume.uuid ?? "Unknown drive", volume.path]
                .compactMap(\.self)
                .filter({ !$0.isEmpty })
                .joined(separator: "/")
        }
    }
}
