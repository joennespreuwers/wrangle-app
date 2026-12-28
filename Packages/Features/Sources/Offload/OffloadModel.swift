import Core
import Foundation
import Observation
import WrangleAPI

@Observable
@MainActor
final class OffloadModel {
    var draft = OffloadDraft()
    var errorMessage: String?

    private(set) var drives = [Drive]()
    private(set) var presets = [PresetInfo]()
    /// The selected preset, for the drives it adds.
    private(set) var preset: Preset?
    private(set) var planState = PlanState.incomplete
    private(set) var isStarting = false

    private var attempt = 0

    private let jobStore: JobStore
    private let driveStore: DriveStore
    private let presetStore: PresetStore
    private let settings: DriveSettings
    private let onStart: (Job.ID) -> Void

    init(
        jobStore: JobStore,
        driveStore: DriveStore,
        presetStore: PresetStore,
        settings: DriveSettings,
        onStart: @escaping (Job.ID) -> Void
    ) {
        self.jobStore = jobStore
        self.driveStore = driveStore
        self.presetStore = presetStore
        self.settings = settings
        self.onStart = onStart
    }

    // MARK: - Loading

    func followDrives() async {
        for await newDrives in await driveStore.drives() {
            drives = newDrives
        }
    }

    /// Keeps the free space current for as long as the drives are on screen.
    func followFreeSpace() async {
        while !Task.isCancelled {
            await driveStore.refreshFreeSpace()
            try? await Ambient.clock.sleep(for: .seconds(5))
        }
    }

    func followPresets() async {
        for await newPresets in await presetStore.presets() {
            presets = newPresets
            if let name = draft.presetName, !newPresets.contains(where: { $0.name == name }) {
                draft.presetName = nil
            }
        }
    }

    func loadPreset() async {
        guard let name = draft.presetName else {
            preset = nil
            return
        }

        let newPreset = try? await presetStore.preset(named: name)
        guard !Task.isCancelled else {
            return
        }

        preset = newPreset
    }

    // MARK: - Planning

    /// What the user has filled in, with the settings for what was left open.
    var request: OffloadRequest? {
        var request = draft.request
        // A preset can ask for a number of copies. Until it's loaded, the daemon has to decide.
        let isOpen = draft.presetName == nil || (preset != nil && preset?.copies == nil)
        if request?.copies == nil, isOpen {
            request?.copies = settings.neededCopies
        }
        return request
    }

    /// How many copies a card needs when the user and the preset don't say.
    var defaultCopies: Int {
        settings.neededCopies.map(Int.init) ?? 2
    }

    /// Changes when the plan is out of date. A drive that appears or disappears can change it too.
    var planKey: PlanKey {
        PlanKey(
            request: request,
            mounts: drives.map(\.mount),
            attempt: attempt
        )
    }

    var canStart: Bool {
        guard case let .ready(plan, request) = planState else {
            return false
        }

        return plan.refusal == nil && request == self.request && !isStarting
    }

    func plan() async {
        guard let request else {
            planState = .incomplete
            return
        }

        planState = .planning
        do {
            // Don't scan the card for every key that's typed.
            try await Ambient.clock.sleep(for: .milliseconds(400))
            let plan = try await jobStore.plan(request)
            try Task.checkCancellation()
            planState = .ready(plan, request)
        } catch {
            // The plan that replaced this one owns the state now.
            guard !Task.isCancelled else {
                return
            }

            planState = .failed(error.localizedDescription)
        }
    }

    func retry() {
        attempt += 1
    }

    // MARK: - Intents

    /// Everything that can be a card: not the Mac's own disk, and not a drive that's copied to.
    var sourceChoices: [Drive] {
        drives.filter({ !$0.isStartupDisk && !draft.destinations.contains($0.mount) })
    }

    var destinationChoices: [Drive] {
        drives.filter({ !$0.isStartupDisk && $0.mount != draft.source && !draft.destinations.contains($0.mount) })
    }

    func drive(at path: String) -> Drive? {
        drives.first(where: { $0.mount == path })
    }

    func chooseSource(_ urls: [URL]) {
        guard let path = urls.first(where: \.isFolder)?.folderPath else {
            return
        }

        draft.source = path
        draft.destinations.removeAll(where: { $0 == path })
    }

    func addDestinations(_ urls: [URL]) {
        for path in urls.filter(\.isFolder).map(\.folderPath) where path != draft.source {
            if !draft.destinations.contains(path) {
                draft.destinations.append(path)
            }
        }
    }

    func removeDestination(_ path: String) {
        draft.destinations.removeAll(where: { $0 == path })
    }

    func addToken() {
        draft.tokens.append(OffloadToken())
    }

    func removeToken(id: OffloadToken.ID) {
        draft.tokens.removeAll(where: { $0.id == id })
    }

    func start() async {
        guard canStart, let request else {
            return
        }

        isStarting = true
        defer {
            isStarting = false
        }

        do {
            let id = try await jobStore.start(request)
            draft.prepareForNextCard()
            onStart(id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private extension URL {
    var isFolder: Bool {
        hasDirectoryPath || (try? resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    /// Without the slash at the end, like the engine writes it.
    var folderPath: String {
        let path = standardizedFileURL.path(percentEncoded: false)
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
