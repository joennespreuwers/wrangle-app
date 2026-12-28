@testable import Core
import Testing

/// The messages are copies of what wrangle 0.4.0 says.
struct EngineMessageTests {
    @Test
    func aMissingDrivePointsToTheAppsOwnButton() {
        let root = "/Volumes/SSD 2/A001"
        let reason = """
        \(root) is not connected; if the drive is mounted at another path now, resume with --dest 2=<path>
        """

        #expect(
            reason.lostDriveReason(root: root)
                == "\(root) is not connected. If it’s mounted somewhere else now, use Resume From Another Location"
        )
    }

    @Test(arguments: [
        "write error: Input/output error (os error 5)",
        "/Volumes/SSD/A001: write error: Input/output error (os error 5)",
        "Device not configured (os error 6)"
    ])
    func aDriveThatIsGoneIsCalledThat(reason: String) {
        #expect(
            reason.lostDriveReason(root: "/Volumes/SSD/A001") == "the drive was disconnected or stopped responding"
        )
    }

    @Test
    func theVerdictSaysTheSame() {
        let reason = "destination 2 (/Volumes/SSD/A001) dropped out: write error: Input/output error (os error 5)"

        #expect(
            reason.engineMessage
                == "Destination 2 (/Volumes/SSD/A001) dropped out: the drive was disconnected or stopped responding"
        )
    }

    @Test
    func otherCausesStayAsTheyAre() {
        // Not a drive that's gone.
        let denied = "cannot create folders: Permission denied (os error 13)"
        #expect(denied.lostDriveReason(root: "/Volumes/SSD/A001") == denied)
        // One bad file on a drive that's still there.
        let badSector = "read error after 3 attempts: Input/output error (os error 5)"
        #expect(badSector.inAppTerms == badSector)
        let full = "destination 1 (/Volumes/SSD/A001) ran out of space: write error: No space left (os error 28)"
        #expect(full.inAppTerms == full)
    }

    @Test
    func sizesAreGivenOnce() {
        let reason = """
        not enough free space on the volume holding /Volumes/SSD: need 17.19 GB, have 6.44 GB (17186965333 and \
        6439141376 bytes)
        """

        #expect(
            reason.engineMessage
                == "Not enough free space on the volume holding /Volumes/SSD: need 17.19 GB, have 6.44 GB"
        )
    }

    @Test(arguments: [
        """
        source /Volumes/A001 is not available (No such file); re-insert the card, or if it is mounted at another path \
        now, resume with --source <path>
        """,
        """
        0 verified copies on distinct physical devices, 2 needed (drives that report no identity count as one; sign \
        off with --unknown-drives-are-separate <initials> if you know they are separate)
        """,
        "it must be one plain folder name; use --path for the folders above it",
        "tokens only work in --path",
        "no destination: give --dest (repeatable) or a preset with destinations",
        "token {production} has no value (set it with --token production=… or in the preset); known: date",
        "source has no folder name to copy into the destination: /. Give the card a name (--name)",
        "the card's name \"A:1\" cannot be a folder on /Volumes/SSD (exFAT): bad; give it a name with --name",
        "another job is writing into /Volumes/SSD/A001 right now; wait for it, or give this card its own folder with --name",
        "it holds another card: C1.MOV is not on this card. Give this card its own folder with --name, or use --existing suffix",
        "it has an MHL history of its own. Use --name or --existing suffix for a new folder",
        "it was left untouched. Move it away and resume, or offload into a new folder (--existing suffix)",
        "to check the copies again, run `wrangle verify <card folder>` on each destination"
    ])
    func noAdviceForTheCommandLineIsLeft(message: String) {
        #expect(!message.engineMessage.contains("--"))
        #expect(!message.engineMessage.contains("`"))
        #expect(!message.engineMessage.contains("<"))
    }
}
