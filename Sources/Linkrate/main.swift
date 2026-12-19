import AppKit
import LinkrateCore
import OSLog

/// Starts the traffic monitor and puts Linkrate in the menu bar.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
	private let preferences = Preferences()
	private lazy var monitor = TrafficMonitor(preferences: preferences)
	private lazy var updater = Updater(
		isIdle: { [weak self] in self?.isIdle ?? false },
		willRelaunch: { [weak self] relaunch in
			self?.allowQuit()
			// The new version opens in the menu bar, as this one was.
			if relaunch == .quietly {
				UserDefaults.standard.set(true, forKey: Self.updatedQuietlyKey)
			}
		}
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
	/// Set when Linkrate is to quit for real: from the panel, for Sparkle to
	/// install an update, or for the Mac to log out or shut down.
	private var isQuitting = false
	private var observers: [NSObjectProtocol] = []
	/// Set when Sparkle installs an update while Linkrate is idle, so the
	/// new version starts in the menu bar rather than opening its window.
	private static let updatedQuietlyKey = "updatedQuietly"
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
		observeQuitAndIdle()
		// Opened by hand, Linkrate opens its window, like any app. Opened at
		// login, or after updating itself quietly, it stays in the menu bar.
		let atLogin = launchedAtLogin
		let defaults = UserDefaults.standard
		let updatedQuietly = defaults.bool(forKey: Self.updatedQuietlyKey)
		defaults.removeObject(forKey: Self.updatedQuietlyKey)
		log.notice(
			"Launched \(atLogin ? "at login" : "by hand", privacy: .public)")
		if !atLogin && !updatedQuietly { appWindow.show() }
	}

	/// Whether no one is using Linkrate: no window open and no test
	/// running, so an update can quit and reopen it unnoticed.
	private var isIdle: Bool {
		!appWindow.isOpen && !settings.isOpen && !speedTest.isRunning
	}

	/// Lets the next quit through.
	///
	/// If it hasn't come within a few seconds, as when Sparkle's relaunch
	/// fails, ⌘Q goes back to closing the windows.
	private func allowQuit() {
		isQuitting = true
		DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
			self?.isQuitting = false
		}
	}

	private func observeQuitAndIdle() {
		observers = [
			// A second sign of logging out, restarting or shutting down,
			// besides the reason on the quit event.
			NSWorkspace.shared.notificationCenter.addObserver(
				forName: NSWorkspace.willPowerOffNotification,
				object: nil,
				queue: .main
			) { [weak self] _ in
				MainActor.assumeIsolated { self?.isQuitting = true }
			},
			// Closing a window may leave Linkrate idle. The window still
			// counts as open while it closes, so look on the next turn.
			NotificationCenter.default.addObserver(
				forName: NSWindow.willCloseNotification,
				object: nil,
				queue: .main
			) { [weak self] _ in
				DispatchQueue.main.async {
					MainActor.assumeIsolated { self?.updater.installIfIdle() }
				}
			},
		]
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
