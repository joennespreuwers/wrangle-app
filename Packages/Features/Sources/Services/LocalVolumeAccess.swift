import AppKit
import Core
import ImageIO

struct LocalVolumeAccess: VolumeAccess {
    func cardContents(of mount: String) async -> CardContents? {
        await Task.detached {
            CardInspector(root: URL(filePath: mount, directoryHint: .isDirectory)).inspect()
        }
        .value
    }

    func existingFolders(among paths: [String]) async -> Set<String> {
        await Task.detached {
            Set(paths.filter { path in
                var isFolder: ObjCBool = false
                return FileManager.default.fileExists(atPath: path, isDirectory: &isFolder) && isFolder.boolValue
            })
        }
        .value
    }

    func createFolder(_ path: String) async throws {
        try await Task.detached {
            try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        }
        .value
    }

    func eject(_ mount: String) async throws {
        try await Task.detached {
            try NSWorkspace.shared.unmountAndEjectDevice(at: URL(filePath: mount, directoryHint: .isDirectory))
        }
        .value
    }

    @MainActor
    func chooseFolder(message: String, startingAt path: String?) async -> String? {
        let panel = NSOpenPanel()
        panel.message = message
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = path.map({ URL(filePath: $0, directoryHint: .isDirectory) })
        NSApp.activate()
        guard await panel.begin() == .OK else {
            return nil
        }

        return panel.url?.standardizedFileURL.path(percentEncoded: false)
    }
}

/// Recognizes a camera card by the folders that cameras make, and reads what's on it.
struct CardInspector {
    let root: URL

    func inspect() -> CardContents? {
        guard
            let names = try? FileManager.default.contentsOfDirectory(atPath: root.path(percentEncoded: false)),
            names.contains(where: Self.isCameraFolder)
        else {
            return nil
        }

        var clips = 0
        var photos = 0
        var firstDate: Date?
        var metadata: URL?
        var photo: URL?
        let files = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )
        while let file = files?.nextObject() as? URL {
            let type = file.pathExtension.lowercased()
            if Self.videoTypes.contains(type) {
                clips += 1
            } else if Self.photoTypes.contains(type) {
                photos += 1
                photo = photo ?? file
            } else {
                if type == "xml", metadata == nil, file.path(percentEncoded: false).contains("/CLIP/") {
                    metadata = file
                }
                continue
            }

            let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            if let date, date < firstDate ?? .distantFuture {
                firstDate = date
            }
        }

        return CardContents(
            clips: clips,
            photos: photos,
            camera: metadata.flatMap(Self.camera(inMetadata:)) ?? photo.flatMap(Self.camera(inPhoto:)),
            shootDate: firstDate
        )
    }

    // MARK: - Recognizing

    static func isCameraFolder(_ name: String) -> Bool {
        let name = name.uppercased()
        return ["DCIM", "PRIVATE", "XDROOT", "M4ROOT", "AVCHD", "BPAV", "CLIPS", "CONTENTS"].contains(name)
            // RED magazines, and reels of ARRI cameras such as A001R1AB or A_0001_1AB2.
            || name.hasSuffix(".RDM")
            || name.wholeMatch(of: /[A-Z]\d{3}[RC][A-Z0-9]{2,4}|[A-Z]_\d{4}_[A-Z0-9]{4}/) != nil
    }

    private static let videoTypes: Set = [
        "ari", "arx", "avi", "braw", "cine", "crm", "insv", "m2ts", "mov", "mp4", "mts", "mxf", "r3d"
    ]
    private static let photoTypes: Set = [
        "arw", "cr2", "cr3", "dng", "heic", "hif", "jpeg", "jpg", "nef", "orf", "raf", "rw2"
    ]

    // MARK: - Camera

    /// Sony writes the model next to every clip: `<Device manufacturer="Sony" modelName="ILME-FX3"/>`.
    private static func camera(inMetadata file: URL) -> String? {
        guard
            let text = try? String(contentsOf: file, encoding: .utf8),
            let match = text.firstMatch(of: /modelName="([^"]+)"/)
        else {
            return nil
        }

        return shortName(String(match.output.1))
    }

    private static func camera(inPhoto file: URL) -> String? {
        guard
            let source = CGImageSourceCreateWithURL(file as CFURL, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let details = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any],
            let model = details[kCGImagePropertyTIFFModel] as? String
        else {
            return nil
        }

        return shortName(model)
    }

    /// "ILME-FX3" is the FX3.
    static func shortName(_ model: String) -> String {
        let name = model.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        return name.hasPrefix("ILME-") ? String(name.dropFirst(5)) : name
    }
}
