import Core

extension JobIssue {
    /// - Parameter roots: The card's folder on each destination, as far as they're known.
    func text(roots: [String]) -> String {
        let root = destination.flatMap({ roots.indices.contains(Int($0)) ? roots[Int($0)] : nil })
        let place = root ?? destination.map({ "destination \($0 + 1)" }) ?? "the card"
        return switch kind {
        case .destinationLost:
            """
            \(place.capitalizedSentence) dropped out: \(reason.lostDriveReason(root: root)). The other destinations \
            continue.
            """

        case .fileFailed:
            "\(path ?? "A file") failed on \(place): \(reason.inAppTerms)"

        case .retry:
            "\(path ?? "A file") is being tried again on \(place): \(reason.inAppTerms)"
        }
    }
}
