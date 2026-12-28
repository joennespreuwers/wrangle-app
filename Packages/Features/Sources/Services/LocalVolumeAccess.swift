import AppKit
import Core
import ImageIO

struct LocalVolumeAccess: VolumeAccess {
    func cardContents(of mount: String, isKnownCard: Bool) async -> CardContents? {
        await Task.detached {
            CardInspector(root: URL(filePath: mount, directoryHint: .isDirectory)).inspect(isKnownCard: isKnownCard)
        }
        .value
    }

    func files(in folder: String) async -> FolderFiles? {
        await Task.detached {
            FolderFiles(contentsOf: URL(filePath: folder, directoryHint: .isDirectory))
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

extension FolderFiles {
    /// `nil` when a part of it can't be read: half a list would make a copy look complete.
    init?(contentsOf root: URL) {
        var sizes = [String: UInt64]()
        var folders = [""]
        while let folder = folders.popLast() {
            let url = folder.isEmpty ? root : root.appending(path: folder, directoryHint: .isDirectory)
            let path = url.path(percentEncoded: false)
            guard let names = try? FileManager.default.contentsOfDirectory(atPath: path) else {
                return nil
            }

            for name in names where !Self.isIgnored(name) {
                let path = folder.isEmpty ? name : "\(folder)/\(name)"
                guard
                    let attributes = try? FileManager.default.attributesOfItem(
                        atPath: root.path(percentEncoded: false) + (root.hasDirectoryPath ? "" : "/") + path
                    )
                else {
                    return nil
                }

                switch attributes[.type] as? FileAttributeType {
                case .typeDirectory:
                    folders.append(path)

                case .typeRegular:
                    sizes[path] = (attributes[.size] as? NSNumber)?.uint64Value ?? 0

                default:
                    // The daemon doesn't copy links and devices either.
                    break
                }
            }
        }
        self.init(sizes)
    }

    /// The same names as `DEFAULT_IGNORE` in wrangle.
    private static func isIgnored(_ name: String) -> Bool {
        name.hasPrefix("._") || [
            ".DS_Store", ".Spotlight-V100", ".fseventsd", ".Trashes", ".TemporaryItems", ".DocumentRevisions-V100",
            "System Volume Information", "$RECYCLE.BIN", "Thumbs.db", "desktop.ini"
        ].contains(name)
    }
}

/// Recognizes a camera card or recorder by the folders that they make, and reads what's on it.
struct CardInspector {
    let root: URL

    func inspect(isKnownCard: Bool = false) -> CardContents? {
        guard
            let names = try? FileManager.default.contentsOfDirectory(atPath: root.path(percentEncoded: false)),
            isKnownCard || names.contains(where: { Self.isCameraFolder($0) || Self.isRecorderFolder($0) })
        else {
            return nil
        }

        var clips = 0
        var photos = 0
        var recordings = 0
        var folders = [String: FolderCount]()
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
            } else if Self.audioTypes.contains(type) {
                recordings += 1
            } else {
                if type == "xml", metadata == nil, file.path(percentEncoded: false).contains("/CLIP/") {
                    metadata = file
                }
                continue
            }

            let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            folders[file.deletingLastPathComponent().path, default: FolderCount()].add(date)
        }

        return CardContents(
            clips: clips,
            photos: photos,
            recordings: recordings,
            camera: metadata.flatMap(Self.camera(inMetadata:)) ?? photo.flatMap(Self.camera(inPhoto:)),
            shootDate: folders.values.compactMap(\.first).min(),
            folders: folders
                // The top of the card is the whole card.
                .filter({ $0.key != root.path })
                .map { path, count in
                    CardFolder(
                        path: path,
                        files: count.files,
                        firstDate: count.first,
                        lastDate: count.last
                    )
                }
                .sorted(by: { ($0.lastDate ?? .distantPast, $0.path) > ($1.lastDate ?? .distantPast, $1.path) })
        )
    }

    private struct FolderCount {
        var files = 0
        var first: Date?
        var last: Date?

        mutating func add(_ date: Date?) {
            files += 1
            if let date {
                first = min(first ?? date, date)
                last = max(last ?? date, date)
            }
        }
    }

    // MARK: - Recognizing

    static func isCameraFolder(_ name: String) -> Bool {
        let name = name.uppercased()
        return ["DCIM", "PRIVATE", "XDROOT", "M4ROOT", "AVCHD", "BPAV", "CLIPS", "CONTENTS", "XFVC"].contains(name)
            // RED magazines, and reels of ARRI cameras such as A001R1AB or A_0001_1AB2.
            || name.hasSuffix(".RDM")
            || name.wholeMatch(of: /[A-Z]\d{3}[RC][A-Z0-9]{2,4}|[A-Z]_\d{4}_[A-Z0-9]{4}/) != nil
    }

    /// Deity and DJI microphones, and Zoom recorders. Not every folder with sound: a drive with music isn't a card.
    static func isRecorderFolder(_ name: String) -> Bool {
        name.uppercased().wholeMatch(of: /DEITY\d*_\d{8}|DJI_AUDIO_\d+|ZOOM\d{4}/) != nil
    }

    private static let videoTypes: Set = [
        "ari", "arx", "avi", "braw", "cine", "crm", "insv", "m2ts", "mov", "mp4", "mts", "mxf", "r3d"
    ]
    private static let audioTypes: Set = ["bwf", "flac", "wav"]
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
