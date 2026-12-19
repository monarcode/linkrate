import AppKit
import LinkrateCore
import OSLog

/// Starts the traffic monitor and puts Linkrate in the menu bar.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
	private let preferences = Preferences()
	private lazy var monitor = TrafficMonitor(preferences: preferences)
	private lazy var updater = Updater(
		willRelaunch: { [weak self] in self?.isQuitting = true }
	)
	private lazy var settings = SettingsWindowController(
		preferences: preferences, updater: updater
	)
	private lazy var speedTest = SpeedTestModel(
		engine: NetworkQualityEngine(), monitor: monitor
	)
	private lazy var appWindow = AppWindowController(
		model: speedTest,
		monitor: monitor,
		preferences: preferences,
		updater: updater,
		openSettings: { [settings] in settings.show() }
	)
	private var statusItem: StatusItemController?
	/// Set when Linkrate is to quit for real: from the panel, or for Sparkle
	/// to install an update.
	private var isQuitting = false
	private let log = Logger(
		subsystem: "dev.monarcode.linkrate", category: "launch"
	)
	private lazy var mainMenu = MainMenu(
		updater: updater,
		openSettings: { [settings] in settings.show() },
		show: { [appWindow] section in appWindow.show(section) }
	)

	func applicationDidFinishLaunching(_ notification: Notification) {
		NSApp.mainMenu = mainMenu.menu
		statusItem = StatusItemController(
			monitor: monitor,
			preferences: preferences,
			openSettings: { [settings] in settings.show() },
			openSpeedTest: { [appWindow] in appWindow.show(.speedTest) },
			quit: { [weak self] in
				self?.isQuitting = true
				NSApp.terminate(nil)
			}
		)
		monitor.start()
		// Opened by hand, Linkrate opens its window, like any app. Opened at
		// login, it stays in the menu bar.
		let atLogin = launchedAtLogin
		log.notice(
			"Launched \(atLogin ? "at login" : "by hand", privacy: .public)")
		if !atLogin { appWindow.show() }
	}

	/// Whether macOS opened Linkrate at login, rather than someone opening
	/// it.
	///
	/// macOS marks the launch event of a login item. Apple documents the
	/// mark, but not that it's set for `SMAppService` login items, which
	/// Open at login uses: the log line above says which it saw.
	private var launchedAtLogin: Bool {
		guard let event = NSAppleEventManager.shared().currentAppleEvent,
			event.eventID == kAEOpenApplication
		else { return false }
		let property = event.paramDescriptor(forKeyword: keyAEPropData)
		return property?.enumCodeValue == keyAELaunchedAsLogInItem
	}

	/// Opening Linkrate while it's running, from the Finder, Launchpad,
	/// Spotlight or the Dock, opens its window.
	func applicationShouldHandleReopen(
		_ sender: NSApplication, hasVisibleWindows flag: Bool
	) -> Bool {
		appWindow.show()
		return false
	}

	/// Only the panel's Quit ends Linkrate.
	///
	/// ⌘Q and the Dock's Quit close its windows, and Linkrate goes on in the
	/// menu bar. Logging out, restarting and shutting down quit it too:
	/// Linkrate mustn't hold them up.
	func applicationShouldTerminate(
		_ sender: NSApplication
	) -> NSApplication.TerminateReply {
		if isQuitting || isEndingSession { return .terminateNow }
		appWindow.close()
		settings.close()
		return .terminateCancel
	}

	/// Whether macOS is quitting Linkrate to log out, restart or shut down.
	///
	/// Its quit event then says why, as the Dock's and ⌘Q's don't.
	private var isEndingSession: Bool {
		guard let event = NSAppleEventManager.shared().currentAppleEvent,
			event.eventClass == kCoreEventClass,
			event.eventID == kAEQuitApplication
		else { return false }
		let reason = AEKeyword(kAEQuitReason)
		return event.attributeDescriptor(forKeyword: reason) != nil
			|| event.paramDescriptor(forKeyword: reason) != nil
	}

	func applicationWillTerminate(_ notification: Notification) {
		// Stops networkQuality too: it would otherwise run on after Linkrate.
		speedTest.stop()
		monitor.stop()
	}
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
// Starts in the menu bar alone, with no Dock icon, even when run outside
// the app bundle, whose Info.plist says the same with LSUIElement. The app
// window brings the Dock icon and the menus while it's open.
application.setActivationPolicy(.accessory)
application.run()
