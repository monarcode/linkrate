<p align="center">
  <img src="./.github/assets/banner.png" width="800" alt="Linkrate: your connection's speed, live in the menu bar. A MacBook shows Linkrate's menu bar item at 412 Mbps down and 9.6 Mbps up, its panel open with the last minute of traffic, and the speed test window with the dial lit lime.">
</p>

<p align="center">
  <b>Your connection's speed, live in the menu bar.</b><br>
  See your download and upload speeds next to the clock,<br>
  and run a speed test whenever you like. Free and open source.
</p>

<p align="center">
  <a href="https://github.com/monarcode/linkrate/releases/latest"><b>Download</b></a>
  &nbsp;·&nbsp;
  <a href="#install">Install</a>
  &nbsp;·&nbsp;
  <a href="./CHANGELOG.md">Changelog</a>
  &nbsp;·&nbsp;
  <a href="#build-from-source">Build from source</a>
</p>

<p align="center">
  <a href="https://github.com/monarcode/linkrate/releases/latest"><img src="https://img.shields.io/github/v/release/monarcode/linkrate?label=release&color=20232a" alt="Latest release"></a>
  <a href="https://github.com/monarcode/linkrate/actions/workflows/ci.yml"><img src="https://github.com/monarcode/linkrate/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="#requirements"><img src="https://img.shields.io/badge/macOS-14%2B-20232a?logo=apple&logoColor=white" alt="macOS 14 and later"></a>
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

Ever wondered why a download is crawling, or whether something is quietly
using your connection? Linkrate puts your Mac's download and upload speeds
next to the clock, so you can see what's going on at a glance. Click it to see the last minute of traffic, the
network you're on and your local IP address, or to run a full speed test.

It works from the traffic numbers macOS already keeps, so it's light
enough to leave running all day.

<p align="center">
  <img src="./.github/assets/screenshots.png" width="800" alt="Two views of Linkrate. Left, the speed test window: a sidebar with Speed Test, History and Usage, and a dial lit lime reading 412 Mbps while it checks the download speed, beside cards for download, upload, latency, jitter, latency under load and data used. Right, the menu bar panel: 412 Mbps down and 9.6 Mbps up, a graph of the last minute, the local IP address, the traffic since launch, and a lime Speed Test button.">
</p>

> **Still early.** Version 0.2 brings speed tests and updates from inside
> the app. Saved test history, daily and monthly data usage, and scheduled
> tests are planned for 0.2.1. The [changelog](./CHANGELOG.md) has what's in
> each release.

## Features

- **Live speeds in the menu bar.** Show download and upload stacked or
  side by side, with or without an icon. The item keeps a fixed width, so
  the rest of your menu bar doesn't jump around as the numbers change.
- **Bits or bytes.** Pick Mbps, the unit your internet provider uses, or
  MB/s, the one you see when a file downloads.
- **The last minute at a glance.** Click the item for a live graph of the
  last minute, the network you're on, your local IP address, and how much
  you've downloaded and uploaded since Linkrate started.
- **No double counting.** Linkrate counts traffic on Wi-Fi, Ethernet and
  tethering. VPN traffic already travels over one of those, so it isn't
  counted twice.
- **Speed tests.** Test your connection against Apple's servers with
  `networkQuality`, the tool built into macOS, and watch the dial follow
  the speed as it's measured. You get download and upload speeds, latency,
  jitter, latency under load and how much data the test used. History
  keeps the tests you've run since you opened Linkrate, and Usage shows how
  much this Mac has downloaded and uploaded in that time.
- **Updates itself.** Check for updates whenever you like, or let Linkrate
  check once a day.
- **Stays out of your way.** Closing the window, or pressing ⌘Q, leaves
  Linkrate in the menu bar. To quit it for good, choose Quit Linkrate in
  its panel.
- **Opens at login**, if you turn that on in Settings.

## Privacy

Linkrate only looks at how much data goes in and out of each network
connection. It never sees which websites you visit or which apps are using
the network. There's no account, no analytics and no tracking.

It goes online in just two cases:

- **When you run a speed test.** `networkQuality` connects to Apple's test
  servers, and Linkrate reads the results.
- **When it checks for updates.** It asks GitHub for the latest version and
  downloads updates from there. It doesn't send anything about your Mac.

## Requirements

A Mac with macOS 14 Sonoma or later. Apple silicon and Intel both work.

## Install

Download the latest `Linkrate-<version>.dmg` from the
[releases page](https://github.com/monarcode/linkrate/releases), open it,
and drag Linkrate into your Applications folder. There's a `.zip` too, if
you'd rather unzip it and move `Linkrate.app` there yourself.

### Opening it the first time

Linkrate isn't notarized by Apple yet, so the first time you open it, macOS
blocks it and warns that it can't check it for malware. Until you allow it,
Linkrate closes as soon as it opens, without showing the warning again, so
it can look as if it crashed. Here's how to allow it:

1. Open Linkrate, and click **Done** when macOS shows the warning.
2. Within an hour, go to **System Settings → Privacy & Security**, scroll
   down to the message about Linkrate and click **Open Anyway**. If the
   message has gone, open Linkrate again to bring it back.
3. Confirm with your password or Touch ID.

You only need to do this once. On macOS 14 you can also Control-click
`Linkrate.app` and choose **Open**.

Each download comes with a `.sha256` file. To check that your download
matches, run this in the folder you downloaded both files to:

```sh
shasum -a 256 -c Linkrate-<version>.dmg.sha256
```

### Updates

From 0.2, Linkrate updates itself with [Sparkle](https://sparkle-project.org).
To check now, choose **Check for Updates…** from the Linkrate menu (it's
there while Linkrate's window is open) or on the About page. The second
time you open Linkrate, it asks whether to check once a day, and whether to
install updates without asking first. You can change either answer in
Settings. Linkrate only installs updates signed with its release key.

Still on 0.1? It can't update itself, so download 0.2 from the releases
page.

### Build from source

You need Xcode with Swift 6. Linkrate is built and tested with Xcode 27.

```sh
git clone https://github.com/monarcode/linkrate.git
cd linkrate
make run
```

`make run` builds `build/Linkrate.app` and opens it. macOS doesn't block
apps you build yourself, so you can skip the Open Anyway steps.

## Contributing

Contributions are welcome. [CONTRIBUTING.md](./CONTRIBUTING.md) explains
how to set up the project and which checks a change needs to pass.

## License and credits

Linkrate is open source, under the [MIT License](./LICENSE).

Its icons come from [Hugeicons](https://hugeicons.com)' free set, under the
[MIT License](./Support/Hugeicons-LICENSE.txt), and it updates itself with
[Sparkle](https://sparkle-project.org), under
[Sparkle's licence](./Support/Sparkle-LICENSE.txt).
