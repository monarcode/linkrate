import AppKit
import LinkrateCore
import Observation

/// Reads the interface counters on a timer and publishes the speeds.
@MainActor
@Observable
final class TrafficMonitor {
	/// The speed over the last interval.
	private(set) var current = Throughput.zero
	/// The last minute or so of speeds, for the panel's graph.
	private(set) var history = ThroughputHistory(capacity: 60)
	/// Bytes received and sent since Linkrate started.
	private(set) var totals = ByteTotals()
	/// The interface carrying internet traffic, or `nil` when offline.
	private(set) var primaryInterface: PrimaryInterface?
	/// When the monitor started counting: what `totals` are since.
	private(set) var startedAt: Date?
	/// Called with each new speed while a speed test runs, for its live
	/// gauge, so the test needs no timer of its own.
	@ObservationIgnored var readingHandler: ((Throughput) -> Void)?

	@ObservationIgnored private var sampler = TrafficSampler()
	@ObservationIgnored private var task: Task<Void, Never>?
	@ObservationIgnored private var wakeObserver: NSObjectProtocol?
	@ObservationIgnored private let preferences: Preferences
	@ObservationIgnored private var readingsSinceInfo = 0

	init(preferences: Preferences) {
		self.preferences = preferences
	}

	func start() {
		guard task == nil else { return }
		startedAt = startedAt ?? .now
		wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
			forName: NSWorkspace.didWakeNotification,
			object: nil,
			queue: .main
		) { [weak self] _ in
			MainActor.assumeIsolated { self?.sampler.reset() }
		}
		task = Task { [weak self] in
			while !Task.isCancelled {
				guard let self else { return }
				self.takeReading()
				let interval = self.preferences.updateInterval
				try? await Task.sleep(
					for: .seconds(interval),
					tolerance: .milliseconds(100)
				)
			}
		}
	}

	func stop() {
		task?.cancel()
		task = nil
		if let wakeObserver {
			NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
		}
		wakeObserver = nil
	}

	/// Reads the network info again now, such as when the panel opens.
	func refreshNetworkInfo() {
		readingsSinceInfo = 0
		primaryInterface = NetworkInfo.primaryInterface()
	}

	private func takeReading() {
		// A failed read skips this interval; the next one compares with the
		// last good reading.
		guard let interfaces = try? InterfaceCounterReader.read() else {
			return
		}
		if let speed = sampler.add(interfaces, at: .now) {
			current = speed
			history.append(speed)
			totals = sampler.totals
			readingHandler?(speed)
		}
		readingsSinceInfo += 1
		if primaryInterface == nil || readingsSinceInfo >= 5 {
			refreshNetworkInfo()
		}
	}
}
