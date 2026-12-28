import Foundation

public extension String {
    /// A message of the daemon, as a sentence for the app.
    var engineMessage: String {
        inAppTerms.capitalizedSentence
    }

    /// The daemon words its advice for the command line. This names the app's own buttons and fields instead. Anything
    /// else stays as it is.
    var inAppTerms: String {
        Self.rewordings.reduce(self) { text, rewording in
            text.replacingOccurrences(
                of: rewording.pattern,
                with: rewording.replacement,
                options: .regularExpression
            )
        }
    }

    /// Why a whole destination dropped out, without the path that the daemon puts in front.
    ///
    /// - Parameter root: The card's folder on that destination.
    func lostDriveReason(root: String?) -> String {
        var reason = self
        if let root, reason.hasPrefix("\(root): ") {
            reason.removeFirst(root.count + 2)
        }
        return reason.replacingOccurrences(
            of: "^\(Self.goneError)$",
            with: Self.goneExplanation,
            options: .regularExpression
        )
        .inAppTerms
    }

    /// I/O error, device not configured, and no such device. For a single file, the first is more likely a bad sector,
    /// so this only counts where a whole destination dropped out.
    private static let goneError = #"(?:[a-z ]+: )?[A-Z][A-Za-z/ ]* \(os error (?:5|6|19)\)"#
    private static let goneExplanation = "the drive was disconnected or stopped responding"

    private static let newFolderChoice = "Copy to a new folder"

    private static let rewordings: [(pattern: String, replacement: String)] = [
        ("(?<=dropped out: )\(goneError)", goneExplanation),
        (
            "; if the drive is mounted at another path now, resume with --dest [0-9]+=<path>",
            ". If it’s mounted somewhere else now, use Resume From Another Location"
        ),
        (
            "; re-insert the card, or if it is mounted at another path now, resume with --source <path>",
            ". Insert the card again. If it’s mounted somewhere else now, use Resume From Another Location"
        ),
        (
            "sign off with --unknown-drives-are-separate <initials> if you know they are separate",
            "if you know they are separate, fill in “Sign-off for unknown drives” under More Options"
        ),
        (
            #"give --dest \(repeatable\) or a preset with destinations"#,
            "choose a drive, or a preset with destinations"
        ),
        ("use --path for the folders above it", "use “Folder on each drive” for the folders above it"),
        ("tokens only work in --path", "tokens only work in “Folder on each drive”"),
        (#"set it with --token [^ ]+=… or in the preset"#, "add it under More Options, or in the preset"),
        (#"Give the card a name \(--name\)"#, "Give the card a name"),
        ("give it a name with --name", "give the card another name"),
        ("give this card its own folder with --name", "give this card another name"),
        (
            "Give this card its own folder with --name, or use --existing suffix",
            "Give this card another name, or choose “\(newFolderChoice)” for “If the folder exists”"
        ),
        (
            "Use --name or --existing suffix for a new folder",
            "Give the card another name, or choose “\(newFolderChoice)” for “If the folder exists”"
        ),
        (#" \(--existing suffix\)"#, ""),
        // The same sizes once more.
        (#"(?<=[A-Z]B) \([0-9]+ and [0-9]+ bytes\)"#, ""),
        (
            "to check the copies again, run `wrangle verify <card folder>` on each destination",
            "to check the copies again, use Check a Copy"
        )
    ]
}
