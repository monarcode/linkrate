# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

<!-- The app itself is native macOS (SwiftPM, SwiftUI/AppKit). The surfaces
impeccable designs here are web-delivered: the GitHub README and its images.
There is no website yet. -->

## Users

Mac users who want to see, at a glance and all day, how fast their
connection is moving right now: people on flaky Wi-Fi, tethering, video
calls or big downloads, and people who check whether they get the speed
they pay for. They meet Linkrate first on its GitHub page.

## Product Purpose

Linkrate is a macOS menu bar app. It shows live download and upload speeds
next to the clock; its panel shows the last minute of traffic, the
interface and local IP. From 0.2 it runs speed tests on a GPU-drawn dial,
in a window of its own, with session History, Usage and About pages, and
updates itself with Sparkle. Success: someone installs it, leaves it in the
menu bar, and forgets it costs anything to run.

## Positioning

It reads the counters macOS already keeps, so it is nearly free to run, and
its menu bar item never changes width as numbers change. It sends nothing
anywhere except to the speed test servers (Apple's, via `networkQuality`,
built into macOS) and GitHub for update checks, with no system profile.

## Operating Context

Runs all day in the menu bar on macOS 14 Sonoma and later, Apple silicon
and Intel. Distributed from GitHub releases as a DMG and zip, not notarized
yet (users choose Open Anyway once). Open source, MIT.

## Capabilities and Constraints

- Menu bar label: stacked, side by side or icon only; bits or bytes (default
  bytes); icon on or off.
- Panel: download and upload with LED tick rows, last-minute chart, local
  IP, traffic since launch, Speed Test…, Settings…, Quit Linkrate.
- Speed test: latency, download, upload on a 270° logarithmic dial; then
  idle latency, jitter, latency under load, data used, server.
- 0.2.1 (not shipped): saved test history, data usage by day and month,
  scheduled tests. Never claim these as present.

## Brand Commitments

- Name Linkrate, by MONARCH; repo `monarcode/linkrate`.
- Palette, binding: ink #16171D ground, paper #ECEDF1 text, steel #8A8D99
  secondary, rule #2A2C36 hairlines, Signal Lime #D5F70D the one accent,
  at its exact value, only for what's live (download, the dial's arc, the
  aura). Dark only.
- Typeface SF Pro; icons Hugeicons' free stroke set.
- App icon "Two lanes": a lime lane (download, higher) and a paper lane
  (upload, lower) on an ink squircle. The menu bar glyph is the same lanes.
- Voice: short sentences, plain words, the reader's words.

## Evidence on Hand

- The app's own views, renderable offscreen with made-up readings: the menu
  bar item, the panel, the speed test window with the Metal dial.
- No users, testimonials, download counts or benchmarks: never invent them.

## Product Principles

1. Live, not reported: show the connection as it moves.
2. Light on the Mac: nothing runs that has nothing to do.
3. Private by construction: nothing leaves the Mac except a test or an
   update check.
4. One accent: lime only for what's live.
