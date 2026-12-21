import Core

enum SidebarItem: Hashable {
    case offload
    case folderCheck
    case clipSearch
    case presetList
    case job(Job.ID)
}
