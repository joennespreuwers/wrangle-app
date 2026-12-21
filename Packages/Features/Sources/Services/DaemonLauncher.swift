import Darwin
import Foundation

/// Finds `wrangled` and starts it, detached from the app: an offload continues when the app quits.
struct DaemonLauncher {
    /// Where `wrangled` can be, best first.
    let candidates: [URL]
    /// The one inside the app, if there is one.
    var bundled: URL?

    var executable: URL? {
        candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) })
    }

    /// The daemon inside the app, else one that the user installed with the CLI.
    static func live(environment: [String: String] = ProcessInfo.processInfo.environment) -> Self {
        var locations = [URL]()
        #if DEBUG
        if let path = environment["WRANGLED_PATH"] {
            locations.append(URL(filePath: path))
        }
        #endif
        let builtIn = Bundle.main.url(forAuxiliaryExecutable: "wrangled")
        if let builtIn {
            locations.append(builtIn)
        }
        locations += [
            URL.homeDirectory.appending(path: ".cargo/bin/wrangled"),
            URL(filePath: "/opt/homebrew/bin/wrangled"),
            URL(filePath: "/usr/local/bin/wrangled")
        ]
        return Self(candidates: locations, bundled: builtIn)
    }

    // Setting up `posix_spawn` is one long sequence.
    // swiftlint:disable:next function_body_length
    func launch(_ executable: URL, dataDirectory: URL) throws {
        try FileManager.default.createDirectory(at: dataDirectory, withIntermediateDirectories: true)

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer {
            posix_spawn_file_actions_destroy(&actions)
        }
        let log = dataDirectory.appending(path: "wrangled.log").path(percentEncoded: false)
        posix_spawn_file_actions_addopen(
            &actions,
            STDIN_FILENO,
            "/dev/null",
            O_RDONLY,
            0
        )
        posix_spawn_file_actions_addopen(
            &actions,
            STDOUT_FILENO,
            log,
            O_WRONLY | O_CREAT | O_APPEND,
            0o600
        )
        posix_spawn_file_actions_adddup2(
            &actions,
            STDOUT_FILENO,
            STDERR_FILENO
        )

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer {
            posix_spawnattr_destroy(&attributes)
        }
        // The threads of Swift concurrency block signals, and a new process inherits that. The daemon needs SIGTERM: at
        // logout, that's how it knows to pause its offloads.
        var noSignals = sigset_t()
        sigemptyset(&noSignals)
        posix_spawnattr_setsigmask(&attributes, &noSignals)
        var allSignals = sigset_t()
        sigfillset(&allSignals)
        posix_spawnattr_setsigdefault(&attributes, &allSignals)

        // A session of its own, without any of the app's open files.
        let flags = POSIX_SPAWN_SETSID
            | POSIX_SPAWN_CLOEXEC_DEFAULT
            | POSIX_SPAWN_SETSIGMASK
            | POSIX_SPAWN_SETSIGDEF
        posix_spawnattr_setflags(&attributes, Int16(flags))

        let path = executable.path(percentEncoded: false)
        let arguments = [path, "--data-dir", dataDirectory.path(percentEncoded: false)]
        var argumentPointers = arguments.map({ strdup($0) }) + [nil]
        defer {
            for pointer in argumentPointers {
                free(pointer)
            }
        }

        var processID: pid_t = 0
        let status = posix_spawn(
            &processID,
            path,
            &actions,
            &attributes,
            &argumentPointers,
            environ
        )
        guard status == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: status) ?? .EIO)
        }

        reap(processID)
    }

    /// Collects the exit status, so a daemon that exits doesn't stay behind as a zombie.
    private func reap(_ processID: pid_t) {
        let thread = Thread {
            var status: Int32 = 0
            var result: pid_t
            repeat {
                result = waitpid(
                    processID,
                    &status,
                    0
                )
            } while result == -1 && errno == EINTR
        }
        thread.stackSize = 1 << 16
        thread.start()
    }
}
