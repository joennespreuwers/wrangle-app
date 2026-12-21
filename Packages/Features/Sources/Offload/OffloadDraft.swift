import Foundation
import WrangleAPI

/// What the user has filled in. An option that's `nil` leaves the choice to the preset, or else to the engine.
struct OffloadDraft: Equatable {
    var source: String?
    var destinations = [String]()
    var cardName = ""
    var presetName: String?

    var mode: VerifyMode?
    var hashes = Set<HashAlgo>()
    var copies: Int?
    var existing: ExistingFolder?
    var usesLegacyMHL = false
    var folder = ""
    var shootDate = Date.now
    var tokens = [OffloadToken]()
    /// Initials of whoever vouches that drives without an identity are separate.
    var signOff = ""

    /// `nil` until there's a card and somewhere to copy it to.
    var request: OffloadRequest? {
        guard let source, presetName != nil || !destinations.isEmpty else {
            return nil
        }

        return OffloadRequest(
            source: source,
            destinations: destinations.map(PresetDest.path),
            cardName: cardName.trimmedOrNil,
            preset: presetName.map(PresetRef.name),
            path: folder.trimmedOrNil,
            tokens: tokenValues,
            date: shootDate.formatted(.iso8601.year().month().day().timeZoneOfSystem),
            mode: mode,
            // The first one verifies the copies, so the order has to be stable.
            hash: hashes.isEmpty ? nil : HashAlgo.choices.filter(hashes.contains),
            copies: copies.map(UInt32.init),
            legacyMhl: usesLegacyMHL,
            existing: existing,
            unknownDevicesSignOff: signOff.trimmedOrNil
        )
    }

    /// Ready for the next card: the drives and options usually stay the same during a day. A sign-off never carries
    /// over, because it's about the drives of one offload.
    mutating func prepareForNextCard() {
        source = nil
        cardName = ""
        signOff = ""
        shootDate = .now
    }

    private var tokenValues: [String: String] {
        tokens.reduce(into: [:]) { values, token in
            if let name = token.name.trimmedOrNil, let value = token.value.trimmedOrNil {
                values[name] = value
            }
        }
    }
}

struct OffloadToken: Identifiable, Equatable {
    let id = UUID()
    var name = ""
    var value = ""
}

private extension String {
    var trimmedOrNil: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private extension Date.ISO8601FormatStyle {
    /// The shoot day is the day on the wall, not in Greenwich.
    var timeZoneOfSystem: Self {
        var style = self
        style.timeZone = .current
        return style
    }
}
