import AppKit
import LinkrateCore
import OSLog
import SwiftUI

/// Owns the menu bar item: redraws it as the speeds change, and opens the
/// panel when it's clicked.
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
	private let item = NSStatusBar.system.statusItem(
		withLength: NSStatusItem.variableLength
	)
	private let popover = NSPopover()
	private let monitor: TrafficMonitor
	private let preferences: Preferences
	private let placement = StatusItemPlacement()
	private let visibility = PanelVisibility()
	/// The last value given to `placement`, read here rather than from it so
	/// that redrawing doesn't observe the value it sets.
	private var hiddenByNotch = false
	private var lastCheckedFrame: NSRect?
	private let log = Logger(
		subsystem: "dev.monarcode.linkrate", category: "menu-bar"
	)

	init(
		monitor: TrafficMonitor,
		preferences: Preferences,
		openSettings: @escaping @MainActor () -> Void,
		openSpeedTest: @escaping @MainActor () -> Void,
		quit: @escaping @MainActor () -> Void
	) {
		self.monitor = monitor
		self.preferences = preferences
		super.init()

		popover.behavior = .transient
		// Dark always, like the effetch family's sites (see `Palette`).
		popover.appearance = NSAppearance(named: .darkAqua)
		popover.delegate = self
		let panel = NSHostingController(
			rootView: MenuPanel(
				monitor: monitor,
				preferences: preferences,
				placement: placement,
				visibility: visibility,
				openSettings: { [popover] in
					popover.performClose(nil)
					openSettings()
				},
				openSpeedTest: { [popover] in
					popover.performClose(nil)
					openSpeedTest()
				},
				quit: quit
			)
		)
		// The popover places itself from its content's size when it opens.
		// Without a preferred size up front, SwiftUI reports it a moment
		// later, and the popover grows upward over the menu bar.
		panel.sizingOptions = .preferredContentSize
		popover.contentViewController = panel

		if let button = item.button {
			button.target = self
			button.action = #selector(togglePanel)
			button.imagePosition = .imageOnly
		}
		trackChanges { [weak self] in self?.redraw() }
	}

	func popoverWillShow(_ notification: Notification) {
		visibility.isShown = true
		// While the app window is open, Linkrate is a regular app, and a
		// regular app's popover opens on its own desktop, not over another
		// app's full-screen Space, where the click came from. As a menu bar
		// app, it gets this for free.
		popover.contentViewController?.view.window?.collectionBehavior.insert(
			.fullScreenAuxiliary
		)
	}

	func popoverDidClose(_ notification: Notification) {
		visibility.isShown = false
	}

	@objc private func togglePanel() {
		if popover.isShown {
			popover.performClose(nil)
		} else if let button = item.button {
			monitor.refreshNetworkInfo()
			popover.show(
				relativeTo: button.bounds, of: button, preferredEdge: .minY
			)
			popover.contentViewController?.view.window?.makeKey()
		}
	}

	private func redraw() {
		guard let button = item.button else { return }
		let unit = preferences.rateUnit
		let download = QuantityFormatter.rate(
			bytesPerSecond: monitor.current.download, unit: unit
		)
		let upload = QuantityFormatter.rate(
			bytesPerSecond: monitor.current.upload, unit: unit
		)
		button.image = StatusLabelRenderer.image(
			for: .init(
				download: download,
				upload: upload,
				unit: unit,
				style: preferences.labelStyle,
				showsIcon: preferences.showsIcon
			),
			height: NSStatusBar.system.thickness
		)
		let summary = "Download \(download), upload \(upload)"
		button.toolTip = summary
		button.setAccessibilityLabel("Linkrate: \(summary)")
		checkNotch()
	}

	/// Notes whether the notch hides the item.
	///
	/// It runs with every redraw, so it catches the item moving as other apps
	/// add and remove theirs.
	private func checkNotch() {
		guard let window = item.button?.window, let screen = window.screen
		else { return }
		let space = MenuBarSpace(
			leftArea: local(screen.auxiliaryTopLeftArea ?? .zero, on: screen),
			rightArea: local(screen.auxiliaryTopRightArea ?? .zero, on: screen)
		)
		let hidden = space.hides(local(window.frame, on: screen))
		if window.frame != lastCheckedFrame {
			lastCheckedFrame = window.frame
			let frame = window.frame.debugDescription
			log.debug(
				"Item at \(frame, privacy: .public), hidden: \(hidden)"
			)
		}
		guard hidden != hiddenByNotch else { return }
		hiddenByNotch = hidden
		placement.isHiddenByNotch = hidden
	}

	/// Converts a rect to the screen's own coordinates.
	///
	/// Window frames are global; the notch areas may already be local, so
	/// only rects that lie inside the screen's global frame move.
	private func local(_ rect: NSRect, on screen: NSScreen) -> NSRect {
		let frame = screen.frame
		guard !rect.isEmpty, frame.origin != .zero, frame.contains(rect)
		else { return rect }
		return rect.offsetBy(dx: -frame.minX, dy: -frame.minY)
	}
}

/// Where the menu bar item sits, so the panel can explain a hidden item.
@MainActor
@Observable
final class StatusItemPlacement {
	/// Whether the camera housing hides any of the item.
	var isHiddenByNotch = false
}

/// Whether the panel is open.
@MainActor
@Observable
final class PanelVisibility {
	var isShown = false
}

/// Runs `apply` now, and again whenever an observable value it read
/// changes.
@MainActor
func trackChanges(_ apply: @escaping @MainActor () -> Void) {
	withObservationTracking(apply) {
		Task { @MainActor in trackChanges(apply) }
	}
}
