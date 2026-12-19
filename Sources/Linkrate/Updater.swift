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
	@ObservationIgnored private let delegate: Delegate
	@ObservationIgnored private var observations: [NSKeyValueObservation] = []

	/// `willRelaunch` runs just before Sparkle quits Linkrate to install an
	/// update and open the new version.
	init(willRelaunch: @escaping @MainActor () -> Void) {
		delegate = Delegate(willRelaunch: willRelaunch)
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

/// Tells Linkrate when Sparkle is about to quit it, so the quit goes
/// through.
private final class Delegate: NSObject, SPUUpdaterDelegate {
	let willRelaunch: @MainActor () -> Void

	init(willRelaunch: @escaping @MainActor () -> Void) {
		self.willRelaunch = willRelaunch
	}

	func updaterWillRelaunchApplication(_ updater: SPUUpdater) {
		willRelaunch()
	}
}
