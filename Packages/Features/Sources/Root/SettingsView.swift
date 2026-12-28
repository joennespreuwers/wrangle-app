import Core
import SwiftUI

struct SettingsView: View {
    private let settings: DriveSettings

    init(settings: DriveSettings) {
        self.settings = settings
    }

    var body: some View {
        Form {
            Section {
                Picker(
                    "A card is safe to format with",
                    selection: Binding(
                        get: { settings.isOneCopyEnough },
                        set: { settings.isOneCopyEnough = $0 }
                    )
                ) {
                    Text("Two verified copies, on separate drives")
                        .tag(false)

                    Text("One verified copy")
                        .tag(true)
                }
                .pickerStyle(.radioGroup)
            } footer: {
                Text(footer)
                    .font(.callout)
                    .foregroundStyle(settings.isOneCopyEnough ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var footer: LocalizedStringKey {
        if settings.isOneCopyEnough {
            """
            Once you format the card, that drive has the only copy. If it fails, the footage is gone. This counts for \
            new offloads.
            """
        } else {
            "If one drive fails, the other still has everything. This counts for new offloads."
        }
    }
}

#if DEBUG
import Fixtures

#Preview {
    SettingsView(settings: MockDriveSettings())
}
#endif
