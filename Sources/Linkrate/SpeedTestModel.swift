import LinkrateCore
import Observation

/// Runs speed tests, and keeps the latest for the speed test window.
///
/// The app owns it, not the window: closing the window lets a test run
/// on, and opening it again shows where the test is.
@MainActor
@Observable
final class SpeedTestModel {
	enum State {
		/// No test has run yet, or the last one was stopped.
		case ready
		/// A test is running; the progress comes from the interface's
		/// readings.
		case running(SpeedTestProgress)
		/// The last test finished with this result.
		case finished(SpeedTestResult)
		/// The last test failed.
		case failed(SpeedTestError)
	}

	private(set) var state = State.ready
	/// This session's results, newest first.
	///
	/// Kept in memory only: they're gone when Linkrate quits.
	private(set) var results: [SpeedTestResult] = []
	/// The interface's readings during the current or last test, oldest
	/// first, for its traces.
	private(set) var readings: [Throughput] = []

	@ObservationIgnored private let engine: any SpeedTestEngine
	@ObservationIgnored private let monitor: TrafficMonitor
	@ObservationIgnored private var task: Task<Void, Never>?

	init(engine: any SpeedTestEngine, monitor: TrafficMonitor) {
		self.engine = engine
		self.monitor = monitor
	}

	var isRunning: Bool {
		if case .running = state { true } else { false }
	}

	func start() {
		guard task == nil else { return }
		state = .running(SpeedTestProgress())
		readings = []
		monitor.readingHandler = { [weak self] reading in self?.add(reading) }
		task = Task { [weak self, engine] in
			let outcome: State
			do throws(SpeedTestError) {
				outcome = .finished(try await engine.run())
			} catch .cancelled {
				outcome = .ready
			} catch {
				outcome = .failed(error)
			}
			self?.finish(outcome)
		}
	}

	/// Clears the last test from the page, ready for another.
	///
	/// Its result stays in `results`. It does nothing while a test runs.
	func startOver() {
		guard task == nil else { return }
		state = .ready
		readings = []
	}

	/// Stops a running test.
	///
	/// Cancelling stops `networkQuality` at once, so a test doesn't outlive
	/// Linkrate when it quits.
	func stop() {
		task?.cancel()
	}

	private func add(_ reading: Throughput) {
		guard case .running(var progress) = state else { return }
		progress.add(reading)
		state = .running(progress)
		readings = progress.readings
	}

	private func finish(_ outcome: State) {
		monitor.readingHandler = nil
		task = nil
		state = outcome
		if case .finished(let result) = outcome {
			results.insert(result, at: 0)
		} else {
			// A stopped or failed test leaves no traces beside empty values.
			readings = []
		}
	}
}
