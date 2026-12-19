# Changelog

## 0.2.0

Speed tests in a window of Linkrate's own, and updates from inside the app.

### Added

- **The Linkrate window.** Choose Speed Test… in the panel to open
  Linkrate's window: a dark window with rounder corners, a soft glow of
  light behind it, and a sidebar for Speed Test, History, Usage and About.
  While it's open, Linkrate is a regular app, with a Dock icon, a place in
  ⌘-Tab and its own menus (⌘1 to ⌘3 switch sections), on a desktop of its
  own rather than over the app you were using. Close it, or press ⌘Q, and
  Linkrate goes back to the menu bar: only Quit Linkrate in the panel
  quits it. Opening Linkrate from the Finder, Launchpad or Spotlight opens
  the window; opened at login, it starts in the menu bar.
- **Speed test.** Press Start in the middle of the dial to measure your
  connection against Apple's servers with `networkQuality`, the tool built
  into macOS. The dial follows the live speed as the test moves from
  latency to download to upload; then the window shows both speeds with
  their traces, idle latency, jitter, latency under load, the data the test
  used and the server it ran against. Start over brings Start back for
  another test; the result stays in History. A test keeps running if you
  close the window, and stops if you quit Linkrate. If you're offline, it
  says so.
- **History** lists the tests you've run since Linkrate opened.
- **Usage** shows what this Mac has downloaded and uploaded since Linkrate
  opened, the speeds right now and the last minute of traffic.
- **Updates in the app.** Linkrate updates itself with Sparkle: choose
  Check for Updates… in the Linkrate menu. The second time you open it, it
  asks whether to check once a day too, and whether to install updates
  without asking, which it then does while you're not using it; Settings
  can change both later. It installs only updates signed with Linkrate's
  release key, and sends nothing about your Mac. From 0.1, download this
  version by hand.
- **About.** The window's sidebar has an About page, above Settings, which
  About Linkrate in the Linkrate menu opens too: the version, Check for
  Updates with when Linkrate last checked, both update switches, and links
  to the release notes, the source and the issue tracker.

### Changed

- **A deeper, livelier dial.** The speed test's dial is now drawn on
  the GPU: a raised bezel, a recessed well and a domed face, with ticks
  that light up like LEDs and a glowing arc. The needle swings to each
  reading and pulses as it lands, the live speed's digits roll to each
  reading as the panel's do, light runs along the arc while data
  flows, a comet circles while latency is measured, the ticks sweep up
  when the window opens, and a ring of light marks the end of a test.
  The dial and the light behind it glow strongly while a test runs and
  quietly when it's ready or done. Reduce Motion turns the effects off.
  It draws nothing at rest.
- **No pulsing dot.** The panel's header no longer has a pulsing online
  dot, so an open panel uses less CPU; it still names the connection, or
  says offline.
- **The panel matches the window.** The menu bar panel's sections are
  the window's dark glass cards, so the panel stays dark over light
  windows, and lime light glows behind the speeds while traffic flows.
  Each speed has a row of ticks lit up to it, on the same scale as the
  speed test's dial, and Speed Test is now a lime button. Its rolling
  digits are drawn on the GPU, so an open panel uses less CPU while
  traffic flows.
- **A new typeface and icons.** The panel, the window and Settings are set
  in SF Pro, the system font, like the menu bar item, and their icons come
  from Hugeicons' stroke set, which ships inside the app.

### Fixed

- **Linkrate no longer keeps a CPU core busy after you close the panel.**
  Once the panel had been opened, its rolling digits kept animating while
  it was closed, using about 40% of one core all day. Now the digits only
  roll while the panel is open.

## 0.1.0

The first version: live download and upload speeds in the menu bar.

### Added

- **Live speeds in the menu bar.** Linkrate shows download and upload
  speeds next to the clock, updated every second. Choose stacked, side by
  side or icon only, with or without the icon. The item keeps its width as
  numbers change, so the menu bar doesn't shift.
- **Bits or bytes.** Show speeds in Mbps, as ISPs quote them, or in MB/s.
- **The panel.** Click the menu bar item for the current speeds, a graph of
  the last minute, and the connection: whether you're online and through
  what, your local IP address, and the traffic since Linkrate started. It
  shares the dark ink, paper and lime look of effetch and its siblings. A
  pulsing dot shows you're online, the figures roll to each new reading,
  and each direction's badge lights up while data flows. With Reduce
  Motion on, the dot holds still and figures change without rolling.
  The panel and Settings are set in Geist and Geist Mono, which ship
  inside the app.
- **Liquid Glass on macOS 26 and later.** The panel, its buttons and the
  Settings window are glass; earlier macOS versions keep their own look.
- **An app icon.** Two lanes passing each other, lime for download and
  paper for upload, with Liquid Glass on macOS 26 and later. The same two
  lanes mark Linkrate in the menu bar and the panel.
- **Notch-aware.** On a MacBook with a notch, when the camera housing
  covers part of the menu bar item, the panel says so and how to move it.
- **Settings.** Units, label style, the icon, how often speeds update
  (every 1, 2 or 5 seconds), and opening at login.
- **A disk image to install from.** Each release has
  `Linkrate-<version>.dmg`: open it and drag Linkrate to Applications. A
  zip is there too.
- Speeds count Wi-Fi, Ethernet and tethering, and leave out VPN tunnels,
  whose traffic would otherwise count twice. They read the 64-bit counters
  `netstat -ib` reads, so they stay right past 4 GB, and they start afresh
  after the Mac wakes rather than showing a spike.
