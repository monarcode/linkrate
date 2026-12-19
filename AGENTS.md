# Agent instructions

Linkrate: a macOS menu bar app that shows live download and upload speeds,
with a panel for the last minute of traffic and, from 0.2, speed tests,
history and data usage. It's a SwiftPM package: `LinkrateCore` holds the
logic, `Linkrate` is the app, and `scripts/bundle.sh` wraps the app in
`build/Linkrate.app`. It's distributed from GitHub and the website, not the
Mac App Store.

## Start here

- `.docs/ROADMAP.md` is the design, the phased plan and the record of
  settled decisions ("Decisions made", "Open decisions"). Read it before any
  work, tick its boxes as items land, and add each new decision there.
- `.docs/` is gitignored and lives on the maintainer's machine. Never commit
  it, and never link to it from the README, the docs or the code. If it's
  missing, ask for it.

## Rules

1. **Don't trust memory for Apple APIs.** The toolchain is newer than most
   examples online. Before using an API from AppKit, SwiftUI, Swift Charts,
   SystemConfiguration, ServiceManagement or Darwin, read its declaration in
   the SDK (`xcrun --show-sdk-path`, or Xcode's generated interface) and its
   availability. Kernel interfaces differ from their headers too: the
   routing socket's 64-bit interface counters hold 32-bit values, for
   example.
2. **Verify tool flags against current docs** (swift, swift-format,
   xcodebuild, codesign, notarytool, GitHub Actions). If a flag doesn't
   exist, find its current equivalent rather than guessing.
3. **Runtime target: macOS 14 Sonoma and later, Apple silicon and Intel.**
   Anything newer goes behind `if #available`, with a fallback. No private
   frameworks or APIs, and nothing that needs root: the app must run, and
   later notarize, as a plain signed app.
4. **Behaviour belongs in `LinkrateCore`.** Reading counters, working out
   speeds, formatting, and later the speed test engine and the history
   store, live there, with tests. The app target only schedules, observes
   and draws. State lives in an object the app owns, never at module level.
5. **Never run `git commit`, `git push`, `git tag`**, or anything else that
   writes git history, unless the maintainer explicitly asks. Never commit
   `build/`, `.build/` or `.docs/`, and never touch the staged index.
6. Never run `gh release`, `gh secret` or `gh workflow run`, never trigger
   CI or Actions, never run `notarytool` or sign with a Developer ID, and
   never change repo settings.
7. **Ask before changing a settled decision** (`.docs/ROADMAP.md`,
   "Decisions made"). If the code shows a decision can't work, stop and
   explain why rather than working around it.
8. **Light on the Mac.** Linkrate runs all day. Nothing polls faster than
   the update interval, nothing runs on a timer while it has nothing to do,
   and the menu bar item never changes width as numbers change. Sparkle's
   daily update check is the one scheduled job, and runs only if the user
   said yes to it.
9. **Privacy.** Linkrate never sends data anywhere except to the speed test
   servers the user runs a test against, and never reads which sites or
   hosts an app talks to. The one exception is the update check: Sparkle
   reads the appcast on the latest GitHub release and downloads updates
   from GitHub, with its system profile off (`SUEnableSystemProfiling`).
   A feature that needs a permission (Location for the Wi-Fi name, for
   example) asks only when the user turns it on.

## Code style

- Write clean, maintainable code that reads like the code around it.
- Swift 6 language mode with strict concurrency. UI types are
  `@MainActor`; core types are value types and `Sendable` where they can be.
  Observable state uses `@Observable`, not `ObservableObject`.
- Errors that leave `LinkrateCore` are typed (`throws(CounterReadError)`),
  with cases a caller can match on. Don't throw a plain `NSError` or a
  string.
- No force unwraps, `try!` or implicitly unwrapped optionals: the linter
  fails on them. `precondition` is for programmer errors only.
- Formatting is swift-format's, configured in `.swift-format`: tabs, 3 wide,
  80 columns, as `.editorconfig` says. Run `make format` before `make lint`.

## Comments

- **Public API in `LinkrateCore`** has a `///` comment whose first line says
  what it is or does, in plain words. Then short paragraphs, one idea each:
  what a caller will hit (when it returns `nil`, what it skips), then why it
  works the way it does, when that's surprising.
- **Short sentences, the reader's words.** "The speed since the last
  reading", not "the delta of the cumulative counter".
- **Internal code.** Document only what's non-obvious. A line comment is
  for a race, an ordering constraint, a workaround or a trap for the next
  maintainer, and says why, not what. Never restate the next line.
- Wrap comments at 80 columns, like the code.

## Testing

- Tests use Swift Testing (`import Testing`, `@Test`, `#expect`) and live in
  `Tests/LinkrateCoreTests`, one file per area.
- Test the core with made-up readings: build `InterfaceCounters` by hand
  and pass `ContinuousClock` instants, rather than sleeping or reading the
  real interfaces. One test reads the real interfaces, to catch a broken
  system call.
- Formatting tests pass `Locale(identifier: "en_US_POSIX")`, plus one other
  locale where separators matter.
- The app target has no unit tests. Check UI changes by running the app
  (`make run`) and looking at the menu bar item and the panel in light and
  dark mode, in every label style.

## Working with the maintainer

The maintainer handles commits, pull requests, CI, signing and releases.

- Work one step at a time; the maintainer approves each step before the
  next starts. At each stop, leave the working tree ready, with a summary
  and a suggested Conventional Commit message.
- When a step needs the maintainer (a push, a CI run, a signing
  certificate, a notarization, a release), stop and say exactly what to do,
  with the commands.
- Prepare version bumps (`CFBundleShortVersionString` in
  `Support/Info.plist`) and `CHANGELOG.md` entries as uncommitted edits.
  Each release also raises `CFBundleVersion` by one: Sparkle offers an
  update only when its build number is higher, and
  `scripts/prepare-release.sh` refuses a release that doesn't raise it.
- Never change `SUPublicEDKey` in `Support/Info.plist`. Copies of Linkrate
  already installed accept only updates signed with its private half, the
  maintainer's `SPARKLE_ED_PRIVATE_KEY` secret.
- Between releases, keep `CHANGELOG.md`'s `## Unreleased` section current:
  add each change as it lands, so the release only renames the heading to
  the version.

## Before declaring any work done

Run `make check` and make sure it passes. It runs swift-format's lint, the
debug build, the tests, and a release build of `Linkrate.app`. After a UI
change, also run `make run` and look at the result.
