# Wrangle for macOS

A SwiftUI app around `wrangled`, the daemon of https://github.com/joennespreuwers/wrangle.

- All code is in `Packages/Features`. The Xcode project is generated from `project.yml` with `xcodegen generate`.
- Test: `swift test --package-path Packages/Features`. Run with made-up data: `Scripts/run-demo.sh`.

## Safety

People format camera cards because of what this app says.

- Only the daemon decides that a card is safe to format. Show it only through `Job.isSafeToFormat`, never from an outcome, a count or a progress.
- Everything from a mock or replay has to look like it: `EngineInfo.isSimulated`. `MockDaemon` never becomes a dependency of `Root`.

## Deviations from the architecture

- The generated types of `WrangleAPI` are the domain types. Core depends on that package and doesn't wrap them. Import it where a file uses them.
- `Progress` clashes with Foundation: use `JobProgress`.

## The daemon

- It handles the calls of one connection in order. Slow calls, such as `job.plan`, go through `Engine.callSeparately`, so they never delay a pause.
- `Vendor/wrangle` is a submodule, pinned to a release. Don't edit it. Keep it on the same version as `Config/Engine.xcconfig`.
- `api/fixtures` was recorded with an older daemon. For the wording of messages, read the Rust source.
