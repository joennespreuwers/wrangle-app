# Wrangle for macOS

A free, open-source Mac app for offloading camera cards. Choose a card and your drives, and it copies the card to all of them at once, reads every copy back, and tells you when the card is **safe to format**.

It's a native interface for [wrangle](https://github.com/joennespreuwers/wrangle), which does all of the copying and verifying. An open alternative to ShotPut Pro and Hedge.

> [!WARNING]
> This is an early version. It has only been tested with a mock engine, not yet with real cards and drives. Don't format a card because of it.

## What it does

- **Offload** a card or folder to several drives in one go. Before anything is written, it shows the exact folders, and any problem with the card or drives.
- **Follow** each offload live: stage, speed, time left, and a drive that slows down or drops out.
- **Safe to format, or not**, with every reason. It takes two verified copies on separate drives, or one if you choose that in Settings. That verdict only ever comes from the engine, for a run that has ended.
- **From the menu bar**: plug in a card, and a panel says whether it's copied yet. Make the folders for a new project, copy to your working and backup drives, and eject the card when it's safe.
- **A project for the whole day**: add cards to its rushes as they come in, and the sound recorders at the end of the day. The panel lists what's in it so far.
- **A second copy of the project**: one button copies everything that isn't on your backup drive yet, and checks the cards against the hashes from when they were first copied.
- **Pause and resume**, also after a crash, an unplugged drive, or a card that came back as `NO NAME 1`.
- **Check a copy** later, by comparing a folder with its ASC MHL.
- **Find clips** in every offload you ever did, also on drives that aren't connected.
- **Presets** for drives, folder names, tokens and verification.

Offloads run in a background service, `wrangled`. They continue when you quit the app, and the app and the `wrangle` command line tool show the same offloads.

## Build it

You need macOS 15 or later, Xcode 26 or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) if you change `project.yml`.

```bash
git clone --recurse-submodules https://github.com/joennespreuwers/wrangle-app.git
cd wrangle-app
open Wrangle.xcodeproj
```

### The engine

The app includes the official `wrangled` binary. `Config/Engine.xcconfig` says which release, and what its checksum is:

```bash
Scripts/fetch-engine.sh   # downloads and checks it, into Vendor/bin
```

Run it once after cloning, and again when that file names another release. Without it:

- A Debug build uses the `wrangled` that `cargo install wrangle` installed, or the one in the environment variable `WRANGLED_PATH`.
- A Release build fails, so an app without an engine can't be shipped by accident.

### Try it without cards

```bash
Scripts/run-demo.sh
```

This runs the app with a mock engine that makes up cards and drives, and copies nothing. A banner says so. The drive `FLAKY_SSD` drops out halfway, to show what that looks like.

### Test

```bash
swift test --package-path Packages/Features
```

## How it's organized

| Folder | Contains |
| --- | --- |
| `App` | The entry point, icon and `Info.plist` |
| `Packages/Features` | All code, with a module per feature |
| `Vendor/wrangle` | wrangle itself, as a submodule: its Swift API types and recordings of real offloads, for the tests |
| `Scripts`, `Config` | Getting the engine into the app |

`Services` talks to `wrangled` over its [JSON-RPC API](https://github.com/joennespreuwers/wrangle/blob/main/docs/API.md). `MockDaemon` speaks the same API for tests and the demo.

## License

[Mozilla Public License 2.0](LICENSE), like wrangle.
