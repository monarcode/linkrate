# Changelog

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
