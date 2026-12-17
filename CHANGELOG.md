# Changelog

## Unreleased

The first version: live download and upload speeds in the menu bar.

### Added

- **Live speeds in the menu bar.** Linkrate shows download and upload
  speeds next to the clock, updated every second. Choose stacked, side by
  side or icon only, with or without the icon. The item keeps its width as
  numbers change, so the menu bar doesn't shift.
- **Bits or bytes.** Show speeds in Mbps, as ISPs quote them, or in MB/s.
- **The panel.** Click the menu bar item for the current speeds, a graph of
  the last minute, the interface you're on, your local IP address and the
  traffic since Linkrate started.
- **Liquid Glass on macOS 26 and later.** The panel, its speed cards and
  buttons, and the Settings window are glass; earlier macOS versions keep
  their own look.
- **Notch-aware.** On a MacBook with a notch, when the camera housing
  covers part of the menu bar item, the panel says so and how to move it.
- **Settings.** Units, label style, the icon, how often speeds update
  (every 1, 2 or 5 seconds), and opening at login.
- Speeds count Wi-Fi, Ethernet and tethering, and leave out VPN tunnels,
  whose traffic would otherwise count twice. They read the 64-bit counters
  `netstat -ib` reads, so they stay right past 4 GB, and they start afresh
  after the Mac wakes rather than showing a spike.
