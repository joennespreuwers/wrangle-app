import Core
import Foundation
import WrangleAPI

extension Engine: FolderCheckStore {
    func checks() -> AsyncStream<[VerifyTask]> {
        checkList.makeStream { [weak self] id in
            Task {
                await self?.removeCheckStream(id: id)
            }
        }
    }

    func startCheck(path: String) async throws -> VerifyTask.ID {
        let started = try await call(Methods.verifyStart, VerifyParams(path: path))
        await refreshCheck(id: started.taskId)
        return started.taskId
    }

    func cancelCheck(id: VerifyTask.ID) async throws {
        _ = try await call(Methods.verifyCancel, VerifyRef(taskId: id))
    }

    func updateCheck(id: VerifyTask.ID, filesDone: UInt64) async {
        guard let index = checkList.value.firstIndex(where: { $0.taskId == id }) else {
            // Started by another client, such as the command line.
            await refreshCheck(id: id)
            return
        }

        var list = checkList.value
        list[index].filesDone = filesDone
        checkList.send(list)
    }

    func refreshCheck(id: VerifyTask.ID) async {
        guard let task = try? await call(Methods.verifyGet, VerifyRef(taskId: id)) else {
            return
        }

        var list = checkList.value
        if let index = list.firstIndex(where: { $0.taskId == id }) {
            list[index] = task
        } else {
            list.insert(task, at: 0)
        }
        checkList.send(list)
    }

    /// Only the running checks can have changed while there was no connection.
    func refreshChecks() async {
        for check in checkList.value where check.state == .running {
            do {
                _ = try await call(Methods.verifyGet, VerifyRef(taskId: check.taskId))
                await refreshCheck(id: check.taskId)
            } catch EngineError.refused {
                // A daemon that restarted doesn't know the check anymore, so it never finished.
                markCheckLost(id: check.taskId)
            } catch {
                return
            }
        }
    }

    private func markCheckLost(id: VerifyTask.ID) {
        var list = checkList.value
        guard let index = list.firstIndex(where: { $0.taskId == id }) else {
            return
        }

        list[index].state = .error
        list[index].error = "The engine stopped before the check was done. Start it again."
        checkList.send(list)
    }

    private func removeCheckStream(id: UUID) {
        checkList.removeStream(id: id)
    }
}
