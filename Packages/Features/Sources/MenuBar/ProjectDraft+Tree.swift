struct FolderRow: Identifiable, Equatable {
    let path: String
    let name: String
    let depth: Int
    /// The card's files go in here.
    let isTarget: Bool

    var id: String {
        path
    }
}

extension ProjectDraft {
    /// The folders of the project on a drive, in the order of the Finder.
    func tree(on mount: String) -> [FolderRow] {
        let target = folders + [cardName.folderName].filter({ !$0.isEmpty })
        var rows = (baseCount ..< max(target.count, baseCount)).map { index in
            FolderRow(
                path: ([mount] + target[...index]).joined(separator: "/"),
                name: target[index],
                depth: index - baseCount,
                isTarget: index == target.count - 1
            )
        }
        if let editFolder, let name = editFolder.last {
            rows.append(FolderRow(
                path: ([mount] + editFolder).joined(separator: "/"),
                name: name,
                depth: editFolder.count - 1 - baseCount,
                isTarget: false
            ))
        }
        return rows
    }
}
