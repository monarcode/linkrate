import AppKit
import Observation
import Sparkle

/// Finds new versions of Linkrate and installs them, with Sparkle.
///
/// Linkrate checks when someone chooses Check for Updates. On its second
/// launch Sparkle asks whether to check once a day as well, and whether to
/// install what it finds without asking; Settings can change both. A check
/// reads the feed attached to the latest GitHub release, and sends nothing
/// about the Mac.
///
/// Sparkle installs only an update signed with the key in Info.plist.
@MainActor
@Observable
final class Updater {
	/// Whether Linkrate checks for updates once a day on its own.
	var checksAutomatically: Bool {
		didSet { set(\.automaticallyChecksForUpdates, to: checksAutomatically) }
	}

	/// Whether the daily check downloads and installs an update it finds,
	/// rather than asking first.
	///
	/// Sparkle keeps it off while daily checks are.
	var installsAutomatically: Bool {
		didSet {
			set(\.automaticallyDownloadsUpdates, to: installsAutomatically)
		}
	}

	/// Whether `installsAutomatically` can be turned on: only with daily
	/// checks.
	private(set) var canInstallAutomatically: Bool

	/// Whether a check can start now: not while one is under way.
	private(set) var canCheck: Bool

	/// When Linkrate last checked, or `nil` if it never has.
	private(set) var lastChecked: Date?

	@ObservationIgnored private let controller: SPUStandardUpdaterController
	// Sparkle holds its delegate weakly.
	@ObservationIgnored private let delegate = Delegate()
	@ObservationIgnored private var observations: [NSKeyValueObservation] = []
	@ObservationIgnored private let isIdle: @MainActor () -> Bool
	@ObservationIgnored private let willRelaunch: @MainActor (Relaunch) -> Void
	/// Installs an update Sparkle downloaded on its own, and opens the new
	/// version.
	@ObservationIgnored private var installDownloadedUpdate: (() -> Void)?

	/// Why Sparkle is about to quit Linkrate and open the new version.
	enum Relaunch {
		/// Someone chose Install and Relaunch.
		case asked
		/// An update downloaded on its own is being installed while no one
		/// is using Linkrate.
		case quietly
	}

	/// `isIdle` says whether an update can be installed now, which quits
	/// Linkrate for a moment. `willRelaunch` runs just before Sparkle quits
	/// it to install one.
	init(
		isIdle: @escaping @MainActor () -> Bool,
		willRelaunch: @escaping @MainActor (Relaunch) -> Void
	) {
		self.isIdle = isIdle
		self.willRelaunch = willRelaunch
		controller = SPUStandardUpdaterController(
			startingUpdater: true, updaterDelegate: delegate,
			userDriverDelegate: nil
		)
		let updater = controller.updater
		checksAutomatically = updater.automaticallyChecksForUpdates
		installsAutomatically = updater.automaticallyDownloadsUpdates
		canInstallAutomatically = updater.allowsAutomaticUpdates
		canCheck = updater.canCheckForUpdates
		lastChecked = updater.lastUpdateCheckDate
		delegate.willRelaunch = { willRelaunch(.asked) }
		delegate.downloaded = { [weak self] install in
			self?.installDownloadedUpdate = install
			self?.installIfIdle()
		}
		// Sparkle's own prompt changes these too.
		observations = [
			watch(\.automaticallyChecksForUpdates) {
				if $0.checksAutomatically != $1 { $0.checksAutomatically = $1 }
			},
			watch(\.automaticallyDownloadsUpdates) {
				if $0.installsAutomatically != $1 { $0.installsAutomatically = $1 }
			},
			watch(\.allowsAutomaticUpdates) { $0.canInstallAutomatically = $1 },
			// The check date has no KVO of its own, and changes as a check
			// ends.
			watch(\.canCheckForUpdates) {
				$0.canCheck = $1
				$0.lastChecked = $0.controller.updater.lastUpdateCheckDate
			},
		]
	}

	/// Checks for a new version now, and shows what it finds, even when
	/// Linkrate is up to date.
	func checkForUpdates() {
		controller.checkForUpdates(nil)
	}

	/// Installs an update downloaded on its own, if there is one and
	/// Linkrate is idle.
	///
	/// Sparkle would otherwise wait for Linkrate to quit, which ⌘Q no longer
	/// does: only the panel's Quit, logging out or restarting would install
	/// it.
	func installIfIdle() {
		guard let install = installDownloadedUpdate, isIdle() else { return }
		installDownloadedUpdate = nil
		willRelaunch(.quietly)
		install()
	}

	private func set(
		_ keyPath: ReferenceWritableKeyPath<SPUUpdater, Bool>, to value: Bool
	) {
		// Setting it again would come back through `watch`.
		guard controller.updater[keyPath: keyPath] != value else { return }
		controller.updater[keyPath: keyPath] = value
	}

	/// Calls `apply` with each new value of one of Sparkle's settings.
	///
	/// Sparkle changes them on the main thread; KVO hands over the value, and
	/// the task brings it back to the main actor.
	private func watch(
		_ keyPath: KeyPath<SPUUpdater, Bool>,
		_ apply: @escaping @Sendable @MainActor (Updater, Bool) -> Void
	) -> NSKeyValueObservation {
		controller.updater.observe(keyPath, options: .new) {
			[weak self] _, change in
			guard let value = change.newValue else { return }
			Task { @MainActor in
				guard let self else { return }
				apply(self, value)
			}
		}
	}
}

/// Passes on what Sparkle says about installing updates.
private final class Delegate: NSObject, SPUUpdaterDelegate {
	var willRelaunch: () -> Void = {}
	/// Takes the call that installs an update downloaded on its own.
	var downloaded: (@escaping () -> Void) -> Void = { _ in }

	func updaterWillRelaunchApplication(_ updater: SPUUpdater) {
		willRelaunch()
	}

	func updater(
		_ updater: SPUUpdater,
		willInstallUpdateOnQuit item: SUAppcastItem,
		immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
	) -> Bool {
		// Linkrate installs it itself, once idle. Until then Sparkle checks
		// for nothing newer, and still installs it if Linkrate quits.
		downloaded(immediateInstallHandler)
		return true
	}
}
