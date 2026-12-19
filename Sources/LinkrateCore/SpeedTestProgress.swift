/// A speed test while it runs: the interface's speeds so far, and which
/// part of the test they show.
///
/// `networkQuality` says nothing until it ends, so the progress comes from
/// Linkrate's own readings of the interface. They include any other
/// traffic on it, which a test usually drowns out.
public struct SpeedTestProgress: Sendable, Equatable {
	/// The part of a test, as the interface's traffic shows it.
	public enum Phase: Sendable, Equatable, CaseIterable {
		/// Measuring round trips on a quiet connection, before the speeds.
		case latency
		/// Downloading as fast as the connection goes.
		case download
		/// Uploading as fast as the connection goes.
		case upload
	}

	/// The speed, in bytes per second, above which a direction counts as
	/// the one under test: 1 Mbps.
	///
	/// Below it is the background traffic every Mac has. On a connection
	/// slower than this, the test stays in `latency` throughout.
	public static let busySpeed: Double = 125_000

	/// The part of the test the readings show now.
	public private(set) var phase: Phase = .latency
	/// Every reading since the test began, oldest first.
	public private(set) var readings: [Throughput] = []

	public init() {}

	/// Adds the interface's latest reading, and moves on to the next phase
	/// when the traffic shows it has begun.
	public mutating func add(_ reading: Throughput) {
		readings.append(reading)
		phase = Self.phase(after: phase, reading: reading)
	}

	/// The speed of the direction under test, in bytes per second; `nil`
	/// while the test measures latency.
	public var currentSpeed: Double? {
		guard let reading = readings.last else { return nil }
		switch phase {
		case .latency: return nil
		case .download: return reading.download
		case .upload: return reading.upload
		}
	}

	/// The highest download or upload speed so far, in bytes per second.
	public var peak: Double {
		readings.reduce(0) { max($0, $1.download, $1.upload) }
	}

	/// The phase a reading shows, given the phase before it.
	///
	/// A test runs latency, then download, then upload, so a phase never
	/// goes back or skips one. A direction is under test once it's busy and
	/// busier than the other: a download also sends acknowledgements, and an
	/// upload receives them.
	///
	/// The readings are the whole Mac's traffic, so another app's upload
	/// before the download starts doesn't count as the test's upload.
	public static func phase(after phase: Phase, reading: Throughput) -> Phase {
		let downloading =
			reading.download >= busySpeed && reading.download > reading.upload
		let uploading =
			reading.upload >= busySpeed && reading.upload > reading.download
		switch phase {
		case .latency where downloading: return .download
		case .download where uploading: return .upload
		default: return phase
		}
	}
}
