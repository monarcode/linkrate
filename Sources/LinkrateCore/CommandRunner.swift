import Darwin
import Foundation
import os

/// What a command printed, and how it ended.
public struct CommandOutput: Sendable, Equatable {
	/// The command's exit status: 0 when it succeeded.
	public var status: Int32
	/// Everything the command wrote to its standard output.
	public var standardOutput: Data
	/// Everything the command wrote to its standard error.
	public var standardError: Data

	public init(status: Int32, standardOutput: Data, standardError: Data) {
		self.status = status
		self.standardOutput = standardOutput
		self.standardError = standardError
	}
}

/// Why a command didn't run to its end.
public enum CommandError: Error, Equatable {
	/// There's no executable file at the path.
	case notFound
	/// The system couldn't start the command, for the reason given.
	case launchFailed(reason: String)
	/// The command ran past its time limit, and was stopped.
	case timedOut
	/// The task that ran the command was cancelled, and the command stopped.
	case cancelled
}

/// Runs a command and collects what it prints.
///
/// The speed test runs `networkQuality` through one, so tests can stand in
/// a runner that returns saved output instead of spending real data.
public protocol CommandRunner: Sendable {
	/// Runs the executable at `executable` with `arguments`, and returns
	/// once it ends.
	///
	/// It stops the command and throws when the time limit passes or the
	/// calling task is cancelled. A command that ends with a failing status
	/// isn't an error here: the status is in the output.
	func run(
		_ executable: URL,
		arguments: [String],
		timeLimit: Duration
	) async throws(CommandError) -> CommandOutput
}

/// Runs commands as child processes of Linkrate.
public struct ProcessRunner: CommandRunner {
	public init() {}

	public func run(
		_ executable: URL,
		arguments: [String],
		timeLimit: Duration
	) async throws(CommandError) -> CommandOutput {
		guard FileManager.default.isExecutableFile(atPath: executable.path)
		else { throw .notFound }
		if Task.isCancelled { throw .cancelled }

		let child = ChildProcess(executable: executable, arguments: arguments)
		do {
			try child.start()
		} catch {
			throw .launchFailed(reason: error.localizedDescription)
		}

		let timedOut = OSAllocatedUnfairLock(initialState: false)
		let status = await withTaskCancellationHandler {
			// A task group waits for all its tasks, so whichever way this
			// ends, the process has to exit first: the timer stops it rather
			// than leaving that to the caller.
			await withTaskGroup(of: Int32?.self) { group in
				group.addTask { await child.exitStatus() }
				group.addTask {
					try? await Task.sleep(for: timeLimit)
					if !Task.isCancelled {
						timedOut.withLock { $0 = true }
						child.stop()
					}
					return nil
				}
				var status: Int32 = -1
				for await result in group {
					if let result {
						status = result
						group.cancelAll()
					}
				}
				return status
			}
		} onCancel: {
			child.stop()
		}

		if Task.isCancelled { throw .cancelled }
		if timedOut.withLock({ $0 }) { throw .timedOut }
		return await child.output(status: status)
	}
}

/// One child process, and what it prints.
private final class ChildProcess: @unchecked Sendable {
	// Unchecked because Process and Pipe aren't Sendable. They're set up in
	// init and `start`, which run once before anything else; after that,
	// only terminate(), isRunning and processIdentifier are used, which are
	// safe from any thread. The results are in `Eventually`s, which lock.
	private let process = Process()
	private let outputPipe = Pipe()
	private let errorPipe = Pipe()
	private let exit = Eventually<Int32>()
	private let printed = Eventually<Data>()
	private let printedErrors = Eventually<Data>()

	init(executable: URL, arguments: [String]) {
		process.executableURL = executable
		process.arguments = arguments
		process.standardOutput = outputPipe
		process.standardError = errorPipe
	}

	func start() throws {
		let exit = exit
		process.terminationHandler = { process in
			exit.set(process.terminationStatus)
		}
		try process.run()
		// Read both pipes to their end as the command writes, each on its
		// own thread: a pipe holds only 64 KB, and a command that fills one
		// waits forever for a reader. The reads end when the process exits
		// and its ends of the pipes close.
		for (pipe, result) in [(outputPipe, printed), (errorPipe, printedErrors)]
		{
			let handle = pipe.fileHandleForReading
			DispatchQueue.global(qos: .utility).async {
				result.set((try? handle.readToEnd()) ?? Data())
			}
		}
	}

	/// Waits for the process to exit, and returns its status.
	func exitStatus() async -> Int32 {
		await exit.value()
	}

	/// Asks the process to quit, and makes it quit if it hasn't after three
	/// seconds.
	func stop() {
		guard process.isRunning else { return }
		process.terminate()
		let pid = process.processIdentifier
		let exit = exit
		Task.detached {
			try? await Task.sleep(for: .seconds(3))
			if !exit.isSet { kill(pid, SIGKILL) }
		}
	}

	/// Everything the process printed, once it has exited.
	func output(status: Int32) async -> CommandOutput {
		CommandOutput(
			status: status,
			standardOutput: await printed.value(),
			standardError: await printedErrors.value()
		)
	}
}

/// A value that arrives once, which any number of tasks can wait for.
private final class Eventually<Value: Sendable>: Sendable {
	private let state = OSAllocatedUnfairLock(
		initialState: (
			value: Value?.none,
			waiting: [CheckedContinuation<Value, Never>]()
		)
	)

	var isSet: Bool {
		state.withLock { $0.value != nil }
	}

	/// Sets the value, and wakes everything waiting for it.
	///
	/// Only the first value counts.
	func set(_ value: Value) {
		let waiting = state.withLock { state in
			guard state.value == nil else {
				return [CheckedContinuation<Value, Never>]()
			}
			state.value = value
			defer { state.waiting = [] }
			return state.waiting
		}
		for continuation in waiting { continuation.resume(returning: value) }
	}

	/// The value, once it has been set.
	func value() async -> Value {
		await withCheckedContinuation { continuation in
			let value = state.withLock { state -> Value? in
				if let value = state.value { return value }
				state.waiting.append(continuation)
				return nil
			}
			if let value { continuation.resume(returning: value) }
		}
	}
}
