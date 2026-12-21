import Foundation
import WrangleAPI

extension MockDaemon {
    /// A folder with "FLAKY" in its path has problems. Every other one is fine.
    func startCheck(path: String) -> VerifyStarted {
        let id = "check-\(UUID().uuidString.prefix(8).lowercased())"
        let task = VerifyTask(
            taskId: id,
            path: path,
            state: .running,
            filesDone: 0
        )
        world.withLock({ $0.checks.append(task) })
        Task.detached { [self] in
            for file in 1 ... 12 {
                try? await Task.sleep(for: pace.step * 4)
                guard (try? check(id))?.state == .running else {
                    return
                }

                update(id, { $0.filesDone = UInt64(file) })
                emit(
                    .verifyProgress(
                        EventVerifyProgress(
                            taskId: id,
                            filesDone: UInt64(file),
                            current: "CLIPS/C\(file).MXF"
                        )
                    )
                )
            }

            let isOK = !path.contains("FLAKY")
            end(
                id,
                state: isOK ? .ok : .mismatch,
                result: isOK ? .passed : .failed
            )
        }
        return VerifyStarted(taskId: id)
    }

    func check(_ id: String) throws -> VerifyTask {
        guard let check = world.withLock({ $0.checks.first(where: { $0.taskId == id }) }) else {
            throw RpcError(code: -32_001, message: "no verify task \(id)")
        }

        return check
    }

    func cancelCheck(_ id: String) throws -> Empty {
        guard try check(id).state == .running else {
            throw RpcError(code: -32_002, message: "verify task \(id) already ended")
        }

        end(
            id,
            state: .cancelled,
            result: nil
        )
        return Empty()
    }

    private func end(
        _ id: String,
        state: VerifyState,
        result: VerifyResult?
    ) {
        update(id) { check in
            check.state = state
            check.result = result
        }
        emit(.verifyDone(EventVerifyDone(
            taskId: id,
            state: state,
            exitCode: state == .ok ? 0 : 3
        )))
    }

    private func update(_ id: String, _ change: (inout VerifyTask) -> Void) {
        world.withLock { world in
            guard let index = world.checks.firstIndex(where: { $0.taskId == id }) else {
                return
            }

            change(&world.checks[index])
        }
    }
}

private extension VerifyResult {
    static var passed: Self {
        Self(
            ok: true,
            verified: 12,
            missing: [],
            newFiles: [],
            sizeMismatches: [],
            hashMismatches: [],
            unverifiable: [],
            readErrors: [],
            chainIssues: [],
            referenceIssues: [],
            report: "12 files verified"
        )
    }

    static var failed: Self {
        var result = passed
        result.ok = false
        result.verified = 10
        result.missing = ["CLIPS/A003C011_261220.MXF"]
        result.hashMismatches = [
            HashMismatch(
                path: "CLIPS/A003C004_261220.MXF",
                format: "xxh64",
                expected: "6b6c743e3a3ac877",
                actual: "0093bfe1d2a0c411"
            )
        ]
        result.report = "2 problems"
        return result
    }
}
