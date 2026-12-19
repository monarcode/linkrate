import Testing

@testable import LinkrateCore

private func reading(down: Double, up: Double) -> Throughput {
	Throughput(download: down, upload: up)
}

@Suite("SpeedTestProgress")
struct SpeedTestProgressTests {
	@Test("starts measuring latency, with no speed to show")
	func startsInLatency() {
		var progress = SpeedTestProgress()
		progress.add(reading(down: 2_000, up: 800))
		#expect(progress.phase == .latency)
		#expect(progress.currentSpeed == nil)
	}

	@Test("moves through download to upload as the traffic shows")
	func followsTheTest() {
		var progress = SpeedTestProgress()
		let phases = [
			reading(down: 3_000, up: 1_000),
			// Download: received dominates, with acknowledgements sent.
			reading(down: 5_000_000, up: 150_000),
			reading(down: 6_300_000, up: 160_000),
			// Upload: sent dominates.
			reading(down: 200_000, up: 8_900_000),
		].map { reading -> SpeedTestProgress.Phase in
			progress.add(reading)
			return progress.phase
		}
		#expect(phases == [.latency, .download, .download, .upload])
		#expect(progress.currentSpeed == 8_900_000)
		#expect(progress.peak == 8_900_000)
		#expect(progress.readings.count == 4)
	}

	@Test("never goes back to an earlier phase")
	func neverGoesBack() {
		var progress = SpeedTestProgress()
		progress.add(reading(down: 9_000_000, up: 0))
		progress.add(reading(down: 0, up: 9_000_000))
		progress.add(reading(down: 9_000_000, up: 0))
		progress.add(reading(down: 0, up: 0))
		#expect(progress.phase == .upload)
	}

	@Test("doesn't take another app's upload for the test's")
	func uploadBeforeDownload() {
		var progress = SpeedTestProgress()
		progress.add(reading(down: 0, up: 9_000_000))
		#expect(progress.phase == .latency)
		progress.add(reading(down: 9_000_000, up: 4_000_000))
		#expect(progress.phase == .download)
	}

	@Test("ignores background traffic below 1 Mbps")
	func ignoresBackgroundTraffic() {
		let phase = SpeedTestProgress.phase(
			after: .latency, reading: reading(down: 124_999, up: 0)
		)
		#expect(phase == .latency)
	}

	@Test("shows the speed of the direction under test")
	func currentSpeed() {
		var progress = SpeedTestProgress()
		progress.add(reading(down: 6_000_000, up: 150_000))
		#expect(progress.currentSpeed == 6_000_000)
	}
}

@Suite("SpeedTestError")
struct SpeedTestErrorTests {
	@Test(
		"explains every failure",
		arguments: [
			SpeedTestError.unavailable, .couldNotStart(reason: "denied"),
			.failed(status: 1, message: ""), .failed(status: 1, message: "boom"),
			.noConnection(code: -1009), .testFailed(domain: "X", code: 1),
			.incomplete, .timedOut, .cancelled, .unreadableResult,
		]
	)
	func explains(error: SpeedTestError) {
		#expect(!error.explanation.isEmpty)
		#expect(error.explanation.hasSuffix("."))
	}

	@Test("tells someone offline to check their connection")
	func offline() {
		#expect(
			SpeedTestError.noConnection(code: -1009).explanation.contains("online")
		)
	}
}
