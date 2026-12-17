/// The most recent speeds, oldest first, up to a fixed number.
public struct ThroughputHistory: Sendable, Equatable {
	/// How many speeds it keeps.
	public let capacity: Int
	/// The speeds, oldest first.
	public private(set) var samples: [Throughput] = []

	public init(capacity: Int) {
		precondition(capacity > 0, "A history keeps at least one speed.")
		self.capacity = capacity
	}

	/// Adds a speed, dropping the oldest when full.
	public mutating func append(_ sample: Throughput) {
		if samples.count == capacity { samples.removeFirst() }
		samples.append(sample)
	}

	/// The highest download or upload speed it holds, in bytes per second.
	public var peak: Double {
		samples.reduce(0) { max($0, $1.download, $1.upload) }
	}
}
