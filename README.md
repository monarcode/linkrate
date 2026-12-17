# Linkrate

[![CI](https://github.com/monarcode/linkrate/actions/workflows/ci.yml/badge.svg)](https://github.com/monarcode/linkrate/actions/workflows/ci.yml)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-20232a?logo=apple&logoColor=white)](#requirements)
[![license](https://img.shields.io/badge/license-MIT-blue)](./LICENSE)

**Your connection's speed, live in the menu bar.**

Linkrate shows how fast your Mac is downloading and uploading right now,
next to the clock. Click it for the last minute of traffic as a graph, the
interface you're on and your local IP address. It reads the counters macOS
already keeps, so it costs next to nothing to run, and it never sends your
data anywhere.

> **Early days.** 0.1 is the live menu bar speeds. Speed tests, history and
> data usage come in 0.2. The [changelog](./CHANGELOG.md) lists what each
> release adds.

## Features

- **Live speeds in the menu bar.** Download and upload, stacked or side by
  side, with or without an icon. The item keeps its width, so the menu bar
  doesn't shift as numbers change.
- **Bits or bytes.** Mbps as your ISP quotes it, or MB/s as file sizes are.
- **The last minute at a glance.** A graph of download and upload, the
  current interface and local IP address, and the traffic since Linkrate
  started.
- **Counts what reaches the internet once.** Wi-Fi, Ethernet and tethering
  count; VPN tunnels, whose traffic also crosses one of those, don't count
  twice.
- **Opens at login**, if you want it to.

## Requirements

macOS 14 Sonoma or later, on Apple silicon or Intel.

## Install

Download `Linkrate-<version>.dmg` from the
[releases page](https://github.com/monarcode/linkrate/releases), open it,
and drag Linkrate onto the Applications folder beside it. A
`Linkrate-<version>.zip` is there too, if you'd rather unzip it and move
`Linkrate.app` yourself.

Linkrate isn't notarized by Apple yet, so macOS blocks it the first time
and says it can't check it for malware. Until you allow it, Linkrate quits
the moment it opens, with no message after the first, so it can look as if
it crashed. To open it anyway:

1. Open Linkrate, and choose **Done** when macOS blocks it.
2. Within the hour, open **System Settings → Privacy & Security**, scroll
   down to the message about Linkrate, and choose **Open Anyway**. If the
   message is gone, open Linkrate again to bring it back.
3. Confirm with your password or Touch ID.

You only do this once. On macOS 14 you can instead Control-click
`Linkrate.app` and choose **Open**. Each download has a `.sha256` file beside
it, to check it with `shasum -a 256 -c`.

### Build from source

```sh
git clone https://github.com/monarcode/linkrate.git
cd linkrate
make run
```

`make run` needs Xcode with Swift 6 (built and tested with Xcode 27). It
builds `build/Linkrate.app` and opens it. Built this way, macOS doesn't
block it.

## Contributing

[CONTRIBUTING.md](./CONTRIBUTING.md) sets up the repository and lists the
checks a change has to pass.

## License

[MIT](./LICENSE)

Linkrate ships the [Geist](https://github.com/vercel/geist-font) and
Geist Mono typefaces, under the
[SIL Open Font License 1.1](./Support/Fonts/Geist-OFL.txt).
