import WrangleAPI

public extension Job {
    /// Whether the daemon verified these files on every one of these folders' drives, each on a drive of its own.
    ///
    /// - Parameters:
    ///   - files: What's in the folder now. Files that were added or changed since aren't covered.
    ///   - folder: The folder, as this job's source or as one of its copies.
    ///   - mounts: The drives that need a copy.
    /// - Returns: The copy on each drive, or `nil` when this job doesn't cover all of it.
    func verifiedCopies(of files: FolderFiles, in folder: String, on mounts: [String]) -> [String]? {
        guard
            state == .finished,
            let verdict,
            verdict.safe,
            let report,
            verdict.countedCopies == report.destinations.count,
            source == folder || report.destinations.contains(where: { $0.root == folder }),
            report.folderFiles.media == files.media
        else {
            return nil
        }

        let copies = mounts.compactMap { mount in
            report.destinations.map(\.root).first(where: { $0.hasPrefix("\(mount)/") && $0 != folder })
        }
        return copies.count == mounts.count ? copies : nil
    }
}

public extension JobReport {
    var folderFiles: FolderFiles {
        FolderFiles(files.reduce(into: [:]) { result, file in
            result[file.path] = file.size
        })
    }
}

public extension JobStore {
    /// The jobs as they are now.
    func currentJobs() async -> [Job] {
        for await jobs in await jobs() {
            return jobs
        }
        return []
    }
}
