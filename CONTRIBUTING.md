# Contributing

Use Xcode with Swift 6 (built and tested with Xcode 27) on macOS 14 or
later. The repository is a SwiftPM package: open `Package.swift` in Xcode,
or work from the command line.

```sh
make setup
make check
```

`setup` points git at the repository's hooks, which run the lint before
each commit. `check` runs everything CI runs:

- **The lint.** swift-format, configured in `.swift-format`: tabs 3 wide,
  80 columns. `make format` fixes what it can.
- **The build and the tests.** The tests use Swift Testing and cover
  `LinkrateCore`: reading the interface counters, working out speeds from
  them, and formatting.
- **A release build of the app.** `scripts/bundle.sh` wraps the binary in
  `build/Linkrate.app`, with `Support/Info.plist` and Sparkle's framework,
  and signs it ad hoc.

## Run the app

```sh
make run
```

It builds `build/Linkrate.app`, quits a copy that's already running, and
opens the new one. Linkrate has no Dock icon: look for it in the menu bar.

## How it's built

- `Sources/LinkrateCore` holds the logic, with no UI. Changes to how speeds
  are measured, counted or formatted go here, with tests.
- `Sources/Linkrate` is the app: the menu bar item, the panel and the
  settings window. It reads the counters on a timer and draws the result.
- `Support/Info.plist` is the app's Info.plist, and the home of its version.
- `scripts/bundle.sh` records the SDK the app was built with in its binary.
  SwiftPM writes the deployment target there instead, and macOS then gives
  the app its old design, without Liquid Glass. Run the app from
  `build/Linkrate.app` (`make run`), not with `swift run`, to see it as
  users do.

## Commits

Commit messages follow
[Conventional Commits](https://www.conventionalcommits.org): `feat:`,
`fix:`, `docs:`, `ci:`, `chore:`, with a scope where it helps
(`feat(panel): …`). Add a line to `CHANGELOG.md`'s `## Unreleased` section
for anything a user would notice.
