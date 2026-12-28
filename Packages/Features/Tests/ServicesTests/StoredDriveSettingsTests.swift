import Core
import Foundation
@testable import Services
import Testing

@MainActor
struct StoredDriveSettingsTests {
    @Test
    func needsTwoCopiesUntilTheUserSaysOtherwise() throws {
        let name = "wrangle-settings-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = StoredDriveSettings(defaults: defaults)
        #expect(!settings.isOneCopyEnough)
        #expect(settings.neededCopies == nil)
        settings.isOneCopyEnough = true
        settings.roles = ["AAAA-1111": .working]
        settings.projectsFolder = "2026"
        settings.projects = [Project(folder: "2026/Launch", hasSeveralDays: true, jobIDs: ["a"])]
        settings.labels = ["TX": "TX Boom"]

        let reopened = StoredDriveSettings(defaults: defaults)
        #expect(reopened.neededCopies == 1)
        #expect(reopened.roles == ["AAAA-1111": .working])
        #expect(reopened.projectsFolder == "2026")
        #expect(reopened.projects == settings.projects)
        #expect(reopened.labels == ["TX": "TX Boom"])
    }
}
