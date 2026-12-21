import Foundation
import MockDaemon
import WrangleAPI

// A pretend `wrangled` for developing the app. It copies and verifies nothing.

guard CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--data-dir" else {
    print("usage: mock-wrangled --data-dir <folder>")
    exit(64)
}

let dataDirectory = URL(filePath: CommandLine.arguments[2], directoryHint: .isDirectory).standardizedFileURL

guard dataDirectory != DaemonEndpoint.dataDirectory(environment: [:]).standardizedFileURL else {
    print("Refusing to stand in for the real daemon. Use another folder.")
    exit(64)
}

let daemon = try MockDaemon(dataDirectory: dataDirectory)

daemon.start()
print("Mock daemon in \(dataDirectory.path(percentEncoded: false))")
while true {
    try await Task.sleep(for: .seconds(3_600))
}
