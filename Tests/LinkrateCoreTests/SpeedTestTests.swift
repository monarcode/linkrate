import Foundation
import Testing
import os

@testable import LinkrateCore

private let date = Date(timeIntervalSince1970: 1_797_000_000)

private func fixture(_ name: String) throws -> Data {
	let url = try #require(
		Bundle.module.url(
			forResource: name, withExtension: "json", subdirectory: "Fixtures"
		)
	)
	return try Data(contentsOf: url)
}

private func milliseconds(_ duration: Duration?) -> Double? {
	duration.map {
		Double($0.components.seconds) * 1000
			+ Double($0.components.attoseconds) / 1e15
	}
}

/// Stands in for a process runner: records what it was asked to run, and
/// answers with a set result.
private struct FakeRunner: CommandRunner {
	let answer: Result<CommandOutput, CommandError>
	let calls = OSAllocatedUnfairLock(
		initialState: [(URL, [String], Duration)]())

	func run(
		_ executable: URL,
		arguments: [String],
		timeLimit: Duration
	) async throws(CommandError) -> CommandOutput {
		calls.withLock { $0.append((executable, arguments, timeLimit)) }
		return try answer.get()
	}
}

private func succeeding(_ json: Data) -> FakeRunner {
	FakeRunner(
		answer: .success(
			CommandOutput(status: 0, standardOutput: json, standardError: Data())
		)
	)
}

@Suite("SpeedTest result")
struct SpeedTestResultTests {
	@Test("reads a full test, download then upload")
	func readsSequentialTest() throws {
		let result = try NetworkQualityEngine.result(
			from: fixture("networkQuality-sequential"), date: date
		)
		#expect(result.date == date)
		#expect(result.downloadBytesPerSecond == Double(50_515_200) / 8)
		#expect(result.uploadBytesPerSecond == Double(71_547_792) / 8)
		let idle = try #require(milliseconds(result.idleLatency))
		#expect(abs(idle - 151.658) < 0.001)
		let jitter = try #require(milliseconds(result.jitter))
		#expect(abs(jitter - 1.647) < 0.001)
		let download = try #require(result.downloadResponsiveness)
		#expect(abs(download - 94.775) < 0.001)
		let upload = try #require(result.uploadResponsiveness)
		#expect(abs(upload - 60.416) < 0.001)
		#expect(result.bytesUsed == 64_041_028 + 174_063_616)
		#expect(result.server == "edge-01.example.com")
		#expect(result.interface == "en0")
	}

	@Test("leaves out the upload when the test skipped it")
	func readsDownloadOnlyTest() throws {
		let result = try NetworkQualityEngine.result(
			from: fixture("networkQuality-download-only"), date: date
		)
		#expect(result.downloadBytesPerSecond == Double(38_729_548) / 8)
		#expect(result.uploadBytesPerSecond == nil)
		#expect(result.uploadResponsiveness == nil)
		#expect(result.uploadLoadedLatency == nil)
		#expect(result.bytesUsed == 24_774_837)
	}

	@Test("turns responsiveness back into round-trip time")
	func loadedLatency() throws {
		let result = try NetworkQualityEngine.result(
			from: fixture("networkQuality-sequential"), date: date
		)
		// 94.775 round trips a minute is one every 633 ms.
		let download = try #require(milliseconds(result.downloadLoadedLatency))
		#expect(abs(download - 60_000 / 94.775) < 0.01)
	}

	@Test(
		"rejects output it can't read",
		arguments: [
			"not json",
			"{}",
			#"{"dl_throughput": 1000}"#,
			#"{"base_rtt": "fast", "dl_throughput": 1000}"#,
			#"{"base_rtt": 20, "dl_throughput": 8000, "dl_bytes_transferred": -1}"#,
		]
	)
	func rejectsUnreadableOutput(json: String) {
		#expect(throws: SpeedTestError.unreadableResult) {
			try NetworkQualityEngine.result(from: Data(json.utf8), date: date)
		}
	}

	@Test("has no jitter with a single quiet round trip")
	func jitterNeedsTwoRoundTrips() throws {
		let json =
			#"{"base_rtt": 20, "dl_throughput": 8000, "il_h2_req_resp": [20]}"#
		let result = try NetworkQualityEngine.result(
			from: Data(json.utf8), date: date
		)
		#expect(result.jitter == nil)
		#expect(result.downloadBytesPerSecond == 1000)
	}
}

@Suite("SpeedTest failures")
struct SpeedTestFailureTests {
	@Test(
		"says the servers couldn't be reached, as the tool reports it",
		arguments: [
			("networkQuality-cannot-connect", -1004),
			("networkQuality-unknown-host", -1003),
		]
	)
	func noConnection(fixtureName: String, code: Int) throws {
		let json = try fixture(fixtureName)
		#expect(throws: SpeedTestError.noConnection(code: code)) {
			try NetworkQualityEngine.result(from: json, date: date)
		}
	}

	@Test("passes on any other error the tool reports")
	func otherErrors() {
		let json = #"{"error_domain": "NSPOSIXErrorDomain", "error_code": 22}"#
		#expect(
			throws: SpeedTestError.testFailed(
				domain: "NSPOSIXErrorDomain", code: 22
			)
		) {
			try NetworkQualityEngine.result(from: Data(json.utf8), date: date)
		}
	}

	@Test("fails a test that measured only one direction")
	func incomplete() async throws {
		let engine = NetworkQualityEngine(
			runner: succeeding(try fixture("networkQuality-download-only"))
		)
		await #expect(throws: SpeedTestError.incomplete) {
			try await engine.run()
		}
	}

	@Test("fails a test that measured neither direction")
	func noSpeeds() async {
		let engine = NetworkQualityEngine(
			runner: succeeding(Data(#"{"base_rtt": 20}"#.utf8))
		)
		await #expect(throws: SpeedTestError.incomplete) {
			try await engine.run()
		}
	}
}

@Suite("NetworkQualityEngine")
struct NetworkQualityEngineTests {
	@Test("runs the system's networkQuality, sequentially, with a time limit")
	func runsTheTool() async throws {
		let runner = succeeding(try fixture("networkQuality-sequential"))
		let engine = NetworkQualityEngine(
			runner: runner, timeLimit: .seconds(90), now: { date }
		)
		let result = try await engine.run()
		#expect(result.date == date)
		let calls = runner.calls.withLock { $0 }
		#expect(calls.count == 1)
		#expect(calls.first?.0.path == "/usr/bin/networkQuality")
		#expect(calls.first?.1 == ["-c", "-s"])
		#expect(calls.first?.2 == .seconds(90))
	}

	@Test("reports a failing run with what it printed")
	func reportsFailure() async {
		let runner = FakeRunner(
			answer: .success(
				CommandOutput(
					status: 1,
					standardOutput: Data(),
					standardError: Data("No network connection\n".utf8)
				)
			)
		)
		let engine = NetworkQualityEngine(runner: runner)
		await #expect(
			throws: SpeedTestError.failed(
				status: 1, message: "No network connection"
			)
		) {
			try await engine.run()
		}
	}

	@Test(
		"turns the runner's errors into speed test errors",
		arguments: [
			(CommandError.notFound, SpeedTestError.unavailable),
			(.launchFailed(reason: "no"), .couldNotStart(reason: "no")),
			(.timedOut, .timedOut),
			(.cancelled, .cancelled),
		]
	)
	func mapsRunnerErrors(error: CommandError, expected: SpeedTestError) async {
		let engine = NetworkQualityEngine(
			runner: FakeRunner(answer: .failure(error))
		)
		await #expect(throws: expected) {
			try await engine.run()
		}
	}
}
