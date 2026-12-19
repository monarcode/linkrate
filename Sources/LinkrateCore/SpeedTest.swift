import Foundation

/// The outcome of one speed test.
public struct SpeedTestResult: Sendable, Equatable, Codable {
	/// When the test finished.
	public var date: Date
	/// The download speed, in bytes per second; `nil` when the test skipped
	/// it.
	public var downloadBytesPerSecond: Double?
	/// The upload speed, in bytes per second; `nil` when the test skipped
	/// it.
	public var uploadBytesPerSecond: Double?
	/// How long a round trip to the test server takes while the connection
	/// is quiet.
	public var idleLatency: Duration
	/// How much the quiet round trips vary: the average change from one to
	/// the next. `nil` with fewer than two of them.
	public var jitter: Duration?
	/// Round trips a minute while downloading, Apple's responsiveness
	/// score (RPM); `nil` when the test skipped the download.
	public var downloadResponsiveness: Double?
	/// Round trips a minute while uploading, Apple's responsiveness score
	/// (RPM); `nil` when the test skipped the upload.
	public var uploadResponsiveness: Double?
	/// The bytes the test sent and received, which count against a data
	/// plan.
	public var bytesUsed: UInt64
	/// The name of the server the test ran against.
	public var server: String?
	/// The interface the test ran over, such as `en0`.
	public var interface: String?

	public init(
		date: Date,
		downloadBytesPerSecond: Double?,
		uploadBytesPerSecond: Double?,
		idleLatency: Duration,
		jitter: Duration?,
		downloadResponsiveness: Double?,
		uploadResponsiveness: Double?,
		bytesUsed: UInt64,
		server: String?,
		interface: String?
	) {
		self.date = date
		self.downloadBytesPerSecond = downloadBytesPerSecond
		self.uploadBytesPerSecond = uploadBytesPerSecond
		self.idleLatency = idleLatency
		self.jitter = jitter
		self.downloadResponsiveness = downloadResponsiveness
		self.uploadResponsiveness = uploadResponsiveness
		self.bytesUsed = bytesUsed
		self.server = server
		self.interface = interface
	}

	/// How long a round trip takes while downloading: the responsiveness
	/// score turned back into time.
	public var downloadLoadedLatency: Duration? {
		downloadResponsiveness.flatMap(Self.roundTrip(responsiveness:))
	}

	/// How long a round trip takes while uploading: the responsiveness
	/// score turned back into time.
	public var uploadLoadedLatency: Duration? {
		uploadResponsiveness.flatMap(Self.roundTrip(responsiveness:))
	}

	private static func roundTrip(responsiveness: Double) -> Duration? {
		guard responsiveness > 0 else { return nil }
		return .seconds(60 / responsiveness)
	}
}

/// Why a speed test didn't give a result.
public enum SpeedTestError: Error, Equatable {
	/// This Mac has no `networkQuality`, which macOS has included since
	/// macOS 12.
	case unavailable
	/// The test couldn't start, for the reason given.
	case couldNotStart(reason: String)
	/// The test ended with a failure; `message` is what it printed, which
	/// may be empty.
	case failed(status: Int32, message: String)
	/// The test couldn't reach the test servers: the Mac is offline, or
	/// the servers can't be found or reached. `code` is the `URLError`
	/// code the test reported.
	case noConnection(code: Int)
	/// The test reported an error other than a connection problem.
	case testFailed(domain: String, code: Int)
	/// The test finished without measuring both download and upload.
	case incomplete
	/// The test ran past its time limit, and was stopped.
	case timedOut
	/// The test was cancelled.
	case cancelled
	/// The test finished, but its result couldn't be read.
	case unreadableResult
}

extension SpeedTestError {
	/// What went wrong, in a sentence or two for the person who ran the
	/// test.
	public var explanation: String {
		switch self {
		case .unavailable:
			"This Mac doesn't have networkQuality, the tool Linkrate tests "
				+ "with. It comes with macOS 12 and later."
		case .couldNotStart(let reason):
			"The test couldn't start: \(Self.sentence(reason))"
		case .failed(let status, let message):
			message.isEmpty
				? "The test failed (status \(status))."
				: "The test failed: \(Self.sentence(message))"
		case .noConnection:
			"Apple's test servers couldn't be reached. Check that you're "
				+ "online, then try again."
		case .testFailed(let domain, let code):
			"The test stopped with an error (\(domain) \(code)). Try again."
		case .incomplete:
			"The test ended before it measured both download and upload. "
				+ "Try again."
		case .timedOut:
			"The test took too long, so Linkrate stopped it. Try again."
		case .cancelled:
			"The test was stopped."
		case .unreadableResult:
			"The test finished, but Linkrate couldn't read its result."
		}
	}

	/// Text from the system or the tool, ended with a full stop when it has
	/// none.
	private static func sentence(_ text: String) -> String {
		guard let last = text.last, !".!?".contains(last) else { return text }
		return text + "."
	}
}

/// Something that can run a speed test.
///
/// Linkrate has one engine, `NetworkQualityEngine`. Callers depend on this
/// protocol so another can be added, and so tests can stand one in.
public protocol SpeedTestEngine: Sendable {
	/// Runs one speed test, download then upload, and returns its result.
	///
	/// A test spends real data: typically some hundreds of megabytes on a
	/// fast connection.
	func run() async throws(SpeedTestError) -> SpeedTestResult
}

/// Runs speed tests with `networkQuality`, the tool built into macOS.
///
/// It tests against Apple's servers and picks the server itself. It prints
/// nothing until it ends, so a caller that wants live progress has to watch
/// the interface's own counters while it runs.
public struct NetworkQualityEngine: SpeedTestEngine {
	/// Where macOS keeps the tool.
	public static let tool = URL(filePath: "/usr/bin/networkQuality")

	private let runner: any CommandRunner
	private let timeLimit: Duration
	private let now: @Sendable () -> Date

	/// An engine that stops a test that hasn't finished after `timeLimit`.
	///
	/// A test usually takes under a minute. The tool can hang instead of
	/// failing, such as when its interface goes away, so the engine keeps
	/// its own limit.
	public init(
		runner: any CommandRunner = ProcessRunner(),
		timeLimit: Duration = .seconds(90),
		now: @escaping @Sendable () -> Date = Date.init
	) {
		self.runner = runner
		self.timeLimit = timeLimit
		self.now = now
	}

	/// The tool's arguments: JSON output, and download then upload rather
	/// than both at once.
	///
	/// Running the directions one after the other gives each its own speed
	/// and responsiveness, and lets a live gauge show one at a time. The
	/// tool's own `-M` time limit is left out: it has only been seen on
	/// newer macOS, and the engine's limit covers it.
	public static let arguments = ["-c", "-s"]

	public func run() async throws(SpeedTestError) -> SpeedTestResult {
		let output: CommandOutput
		do {
			output = try await runner.run(
				Self.tool, arguments: Self.arguments, timeLimit: timeLimit
			)
		} catch {
			switch error {
			case .notFound: throw .unavailable
			case .launchFailed(let reason): throw .couldNotStart(reason: reason)
			case .timedOut: throw .timedOut
			case .cancelled: throw .cancelled
			}
		}
		guard output.status == 0 else {
			let message = String(decoding: output.standardError, as: UTF8.self)
			throw .failed(
				status: output.status,
				message: message.trimmingCharacters(in: .whitespacesAndNewlines)
			)
		}
		let result = try Self.result(from: output.standardOutput, date: now())
		guard result.downloadBytesPerSecond != nil,
			result.uploadBytesPerSecond != nil
		else { throw .incomplete }
		return result
	}

	/// Reads the result from the JSON that `networkQuality -c` prints.
	///
	/// The tool exits successfully even when a test fails, and reports the
	/// failure in the JSON: this throws `noConnection` for a connection
	/// problem, and `testFailed` for anything else. It throws
	/// `unreadableResult` when the JSON can't be decoded or has no idle
	/// latency. A speed the test skipped is `nil`.
	///
	/// It reads the per-direction responsiveness that `-s` gives; a test
	/// run without `-s` has only a combined score, which it leaves out.
	public static func result(
		from json: Data,
		date: Date
	) throws(SpeedTestError) -> SpeedTestResult {
		let report: Report
		do {
			report = try JSONDecoder().decode(Report.self, from: json)
		} catch {
			throw .unreadableResult
		}
		if let domain = report.error_domain {
			let code = report.error_code ?? 0
			if domain == NSURLErrorDomain,
				connectionProblems.contains(URLError.Code(rawValue: code))
			{
				throw .noConnection(code: code)
			}
			throw .testFailed(domain: domain, code: code)
		}
		guard let idle = report.base_rtt else { throw .unreadableResult }

		return SpeedTestResult(
			date: date,
			// The tool reports bits per second.
			downloadBytesPerSecond: report.dl_throughput.map { $0 / 8 },
			uploadBytesPerSecond: report.ul_throughput.map { $0 / 8 },
			idleLatency: .milliseconds(idle),
			jitter: jitter(report.il_h2_req_resp ?? []),
			downloadResponsiveness: report.dl_responsiveness,
			uploadResponsiveness: report.ul_responsiveness,
			bytesUsed: (report.dl_bytes_transferred ?? 0)
				+ (report.ul_bytes_transferred ?? 0),
			server: report.test_endpoint,
			interface: report.interface_name
		)
	}

	/// The `URLError` codes that mean the test servers couldn't be reached.
	private static let connectionProblems: Set<URLError.Code> = [
		.notConnectedToInternet, .cannotFindHost, .cannotConnectToHost,
		.dnsLookupFailed, .networkConnectionLost, .timedOut,
		.internationalRoamingOff, .dataNotAllowed,
	]

	/// The average change between consecutive round trips, in milliseconds.
	private static func jitter(_ roundTrips: [Double]) -> Duration? {
		guard roundTrips.count >= 2 else { return nil }
		let changes = zip(roundTrips, roundTrips.dropFirst()).map {
			abs($1 - $0)
		}
		return .milliseconds(changes.reduce(0, +) / Double(changes.count))
	}

	/// The fields of the tool's JSON that Linkrate reads.
	///
	/// They're named as the tool names them. Times are in milliseconds,
	/// throughput in bits per second. Every field is optional: which appear
	/// depends on the options and on how the test went.
	private struct Report: Decodable {
		var base_rtt: Double?
		var dl_throughput: Double?
		var ul_throughput: Double?
		var dl_responsiveness: Double?
		var ul_responsiveness: Double?
		var dl_bytes_transferred: UInt64?
		var ul_bytes_transferred: UInt64?
		var il_h2_req_resp: [Double]?
		var test_endpoint: String?
		var interface_name: String?
		var error_domain: String?
		var error_code: Int?
	}
}
