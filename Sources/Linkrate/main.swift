import AppKit

/// Starts the traffic monitor and puts Linkrate in the menu bar.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
	private let preferences = Preferences()
	private lazy var monitor = TrafficMonitor(preferences: preferences)
	private lazy var settings = SettingsWindowController(
		preferences: preferences
	)
	private var statusItem: StatusItemController?

	func applicationDidFinishLaunching(_ notification: Notification) {
		statusItem = StatusItemController(
			monitor: monitor,
			preferences: preferences,
			openSettings: { [settings] in settings.show() }
		)
		monitor.start()
	}

	func applicationWillTerminate(_ notification: Notification) {
		monitor.stop()
	}
}

Typeface.register()
let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
// No Dock icon or app menu, even when run outside the app bundle, whose
// Info.plist says the same with LSUIElement.
application.setActivationPolicy(.accessory)
application.run()
