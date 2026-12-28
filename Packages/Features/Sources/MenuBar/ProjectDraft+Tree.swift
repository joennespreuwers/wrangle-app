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
    /// The folders of the project on a drive, the rushes first.
    func tree(on mount: String) -> [FolderRow] {
        let target = folders + [cardName.folderName].filter({ !$0.isEmpty })
        let rows = (baseCount ..< max(target.count, baseCount)).map { index in
            FolderRow(
                path: ([mount] + target[...index]).joined(separator: "/"),
                name: target[index],
                depth: index - baseCount,
                isTarget: index == target.count - 1
            )
        }
        return rows + otherFolders.map { folder in
            FolderRow(
                path: ([mount] + folder).joined(separator: "/"),
                name: folder.last ?? "",
                depth: folder.count - 1 - baseCount,
                isTarget: false
            )
        }
    }
}
