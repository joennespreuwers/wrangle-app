/// The state of the card at a glance. The shape differs, because menu bar icons have no color.
struct MenuBarIcon: Equatable {
    let symbol: String
    let label: String

    init(status: CardStatus?) {
        (symbol, label) = switch status {
        case nil:
            ("sdcard", "Wrangle: no card")

        case .checking, .unknown:
            ("sdcard.fill", "Wrangle: don’t format the card")

        case .notOffloaded:
            ("sdcard.fill", "Wrangle: the card isn’t copied yet")

        case .partlyCopied:
            ("sdcard.fill", "Wrangle: a part of the card is copied")

        case .active:
            ("arrow.triangle.2.circlepath", "Wrangle: the card is being copied")

        case .unfinished, .notSafe:
            ("exclamationmark.triangle.fill", "Wrangle: the card isn’t safe to format")

        case .safe:
            ("checkmark.shield.fill", "Wrangle: the card is safe to format")
        }
    }
}
