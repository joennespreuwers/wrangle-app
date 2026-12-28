@testable import Services
import Testing

struct SystemVolumeTests {
    @Test
    func onlyHidesWhatMacOSHidesOnItsOwnDisk() {
        // Recovery
        #expect(SystemVolume.isHidden(isBrowsable: false, isInternal: true))
        // A drive in a built-in slot, and one that was mounted out of the Finder's sight
        #expect(!SystemVolume.isHidden(isBrowsable: true, isInternal: true))
        #expect(!SystemVolume.isHidden(isBrowsable: false, isInternal: false))
    }

    @Test
    func keepsADriveThatMacOSSaysNothingAbout() {
        #expect(!SystemVolume.isHidden(isBrowsable: nil, isInternal: nil))
        #expect(!SystemVolume.isHidden(isBrowsable: false, isInternal: nil))
        #expect(!SystemVolume.isHidden("/Volumes/There is no such drive"))
    }
}
