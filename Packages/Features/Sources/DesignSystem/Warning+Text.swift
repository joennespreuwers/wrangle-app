import WrangleAPI

public extension Warning {
    /// Says the same as the command line does.
    var message: String {
        switch self {
        case let .sameDevice(warning):
            """
            These destinations are on one physical drive and count as one copy: \
            \(warning.destinations.joined(separator: ", ")).
            """

        case let .destinationOnSourceDevice(warning):
            "\(warning.destination) is on the same physical drive as the card. It isn’t a backup."

        case let .unknownDevice(warning):
            """
            Can’t identify the physical drive of \(warning.path) (\(warning.reason)). It may not count as a separate \
            copy.
            """

        case let .sourceHistory(warning):
            warning.message

        case let .missingFromHistory(warning):
            """
            \(warning.count) files in the card’s MHL history aren’t on the card: \
            \(warning.examples.joined(separator: ", ")).
            """

        case .alreadyOffloaded:
            "A card with exactly these contents was offloaded before."

        case let .mhlNotWritten(warning):
            "No MHL was written on destination \(warning.destination + 1): \(warning.reason)"

        case let .slowDrive(warning):
            warning.message

        case let .symlinksSkipped(warning):
            "\(warning.count) symbolic links on the card aren’t followed or copied."

        case let .specialFilesSkipped(warning):
            "\(warning.count) special files aren’t copied: \(warning.examples.joined(separator: ", "))."

        case let .zeroByteFiles(warning):
            "\(warning.count) files on the card are empty. That’s often a camera fault, so check them."

        case .emptySource:
            "There are no files to copy. Check that this is the right folder, and that the card mounted fully."

        case let .merging(warning):
            """
            \(warning.root) already exists. Its \(warning.existingFiles) files are read again and compared with the \
            card, never overwritten.
            """

        case let .unrecognized(kind):
            "The engine reports “\(kind)”. Update the app for more details."
        }
    }
}

private extension WarningSourceHistory {
    var message: String {
        let checked = "The card has MHL history. Every file is checked against every hash in it."
        guard !addedAlgos.isEmpty else {
            return checked
        }

        return "\(checked) That also needs \(addedAlgos.joined(separator: ", "))."
    }
}

private extension WarningSlowDrive {
    var message: String {
        if bytesPerSec < 1_000 {
            "\(path) has stopped responding. The offload waits for it. Check its cable and port."
        } else if let usualBytesPerSec {
            """
            \(path) has become very slow: \(bytesPerSec.speedText), it was \(usualBytesPerSec.speedText). It slows \
            down the whole offload.
            """
        } else {
            "\(path) is very slow: \(bytesPerSec.speedText). It slows down the whole offload."
        }
    }
}
