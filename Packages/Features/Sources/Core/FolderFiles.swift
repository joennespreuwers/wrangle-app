/// The files in a folder with their sizes, by path from that folder. Without the ones that the daemon ignores.
public struct FolderFiles: Equatable, Sendable {
    public let sizes: [String: UInt64]

    public init(_ sizes: [String: UInt64]) {
        self.sizes = sizes
    }

    /// Without the MHL histories: those grow with every copy that's made.
    public var media: [String: UInt64] {
        sizes.filter({ !$0.key.isInHistory })
    }

    public func subfolder(_ path: String) -> Self {
        let prefix = "\(path)/"
        return Self(sizes.reduce(into: [:]) { result, file in
            if file.key.hasPrefix(prefix) {
                result[String(file.key.dropFirst(prefix.count))] = file.value
            }
        })
    }

    /// The folders of a project that are copied as one: a card with its MHL history, or a folder without any card in
    /// it.
    public var backupFolders: [String] {
        split().folders.sorted()
    }

    /// Files next to those folders, so in none of them.
    public var looseFiles: [String] {
        split().loose.sorted()
    }

    private func split() -> (folders: [String], loose: [String]) {
        var folders = [String]()
        var loose = [String]()

        func visit(_ parents: [String], _ files: [[String]]) {
            let depth = parents.count
            let hasOwnHistory = files.contains(where: { $0.count > depth + 1 && $0[depth].isHistoryFolder })
            let hasHistory = files.contains(where: { file in
                file.dropFirst(depth).dropLast().contains(where: \.isHistoryFolder)
            })
            if depth > 0, hasOwnHistory || !hasHistory {
                folders.append(parents.joined(separator: "/"))
                return
            }

            loose += files.filter({ $0.count == depth + 1 }).map({ $0.joined(separator: "/") })
            for (name, inside) in Dictionary(grouping: files.filter({ $0.count > depth + 1 }), by: { $0[depth] })
                where name != "_reports" && !name.isHistoryFolder {
                visit(parents + [name], inside)
            }
        }

        visit([], sizes.keys.map({ $0.split(separator: "/").map(String.init) }))
        return (folders, loose)
    }
}

private extension String {
    var isHistoryFolder: Bool {
        lowercased() == "ascmhl"
    }

    var isInHistory: Bool {
        split(separator: "/").dropLast().contains(where: { String($0).isHistoryFolder })
    }
}
