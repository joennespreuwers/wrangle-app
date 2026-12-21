import Foundation
import WrangleAPI

/// A preset that's being edited. Fields without a control in the editor stay as they were.
struct PresetDraft: Identifiable, Equatable {
    let id = UUID()
    /// `nil` for a new preset.
    let originalName: String?

    var name: String
    var problem: String?
    var tokens: [Token]
    var rules: [Rule]

    /// Everything but the tokens and rules, which need an identity while they're edited.
    private var base: Preset

    init() {
        self.init(
            originalName: nil,
            name: "",
            preset: Preset()
        )
    }

    init(name: String, preset: Preset) {
        self.init(
            originalName: name,
            name: name,
            preset: preset
        )
    }

    private init(
        originalName: String?,
        name: String,
        preset: Preset
    ) {
        self.originalName = originalName
        self.name = name
        self.tokens = preset.tokens.sorted(by: { $0.key < $1.key }).map({ Token(name: $0.key, value: $0.value) })
        self.rules = preset.cameraRules.map({ Rule(pattern: $0.pattern, camera: $0.camera) })
        self.base = preset
        // Both spellings mean the same, and the picker knows one.
        if base.mode == "source-dest" {
            base.mode = "source+dest"
        }
    }

    var preset: Preset {
        get {
            var result = base
            // The name in the list and in reports. It only differs from the file name when someone wrote it by hand.
            if result.name == nil || result.name == originalName {
                result.name = trimmedName
            }
            result.tokens = tokens.reduce(into: [:]) { values, token in
                let trimmedToken = token.name.trimmingCharacters(in: .whitespaces)
                if !trimmedToken.isEmpty {
                    values[trimmedToken] = token.value
                }
            }
            result.cameraRules = rules.filter({ !$0.pattern.isEmpty }).map { rule in
                CameraRule(pattern: rule.pattern, camera: rule.camera)
            }
            return result
        }
        set {
            base = newValue
        }
    }

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespaces)
    }

    /// The same rule as the daemon: the name is also a file name.
    var canSave: Bool {
        !trimmedName.isEmpty
            && trimmedName.utf8.count <= 100
            && trimmedName.allSatisfy({ $0.isLetter || $0.isNumber || "-_ ".contains($0) })
    }

    struct Token: Identifiable, Equatable {
        let id = UUID()
        var name = ""
        var value = ""
    }

    struct Rule: Identifiable, Equatable {
        let id = UUID()
        var pattern = ""
        var camera = ""
    }
}
