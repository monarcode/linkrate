import Foundation
import Testing

@testable import LinkrateCore

// These run small system tools, never networkQuality: a real speed test
// spends data and takes half a minute.
@Suite("ProcessRunner")
struct ProcessRunnerTests {
	let runner = ProcessRunner()

	@Test("returns what the command printed and its status")
	func collectsOutput() async throws {
		let output = try await runner.run(
			URL(filePath: "/bin/echo"), arguments: ["hello"],
			timeLimit: .seconds(5)
		)
		#expect(output.status == 0)
		#expect(
			String(decoding: output.standardOutput, as: UTF8.self) == "hello\n")
	}

	@Test("reports a failing status without throwing")
	func failingStatus() async throws {
		let output = try await runner.run(
			URL(filePath: "/usr/bin/false"), arguments: [], timeLimit: .seconds(5)
		)
		#expect(output.status == 1)
	}

	@Test("reads output larger than a pipe holds")
	func largeOutput() async throws {
		// 256 KB, four times a pipe's 64 KB buffer.
		let output = try await runner.run(
			URL(filePath: "/bin/dd"),
			arguments: ["if=/dev/zero", "bs=1024", "count=256"],
			timeLimit: .seconds(10)
		)
		#expect(output.status == 0)
		#expect(output.standardOutput.count == 256 * 1024)
	}

	@Test("says when there's no such command")
	func missingCommand() async {
		await #expect(throws: CommandError.notFound) {
			try await runner.run(
				URL(filePath: "/no/such/tool"), arguments: [],
				timeLimit: .seconds(1)
			)
		}
	}

	@Test("stops a command that runs past its time limit")
	func timesOut() async {
		let start = ContinuousClock.now
		await #expect(throws: CommandError.timedOut) {
			try await runner.run(
				URL(filePath: "/bin/sleep"), arguments: ["10"],
				timeLimit: .milliseconds(200)
			)
		}
		#expect(ContinuousClock.now - start < .seconds(5))
	}

	@Test("stops the command when its task is cancelled")
	func cancels() async {
		let start = ContinuousClock.now
		let task = Task {
			try await runner.run(
				URL(filePath: "/bin/sleep"), arguments: ["10"],
				timeLimit: .seconds(30)
			)
		}
		try? await Task.sleep(for: .milliseconds(200))
		task.cancel()
		await #expect(throws: CommandError.cancelled) {
			try await task.value
		}
		#expect(ContinuousClock.now - start < .seconds(5))
	}
}
