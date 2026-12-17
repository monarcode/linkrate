/// Download and upload speeds, in bytes per second.
public struct Throughput: Sendable, Equatable {
	/// Bytes received per second.
	public var download: Double
	/// Bytes sent per second.
	public var upload: Double

	public init(download: Double, upload: Double) {
		self.download = download
		self.upload = upload
	}

	/// No traffic.
	public static let zero = Throughput(download: 0, upload: 0)
}

/// Bytes received and sent over a stretch of time.
public struct ByteTotals: Sendable, Equatable {
	/// Bytes received.
	public var received: UInt64
	/// Bytes sent.
	public var sent: UInt64

	public init(received: UInt64 = 0, sent: UInt64 = 0) {
		self.received = received
		self.sent = sent
	}
}

/// Decides which interfaces count towards the speeds.
///
/// It counts the physical interfaces (`en*`: Wi-Fi, Ethernet, Thunderbolt
/// and USB adapters, and iPhone tethering) while they're up. It leaves out
/// the loopback, VPN tunnels (`utun*`, `ipsec*`), whose traffic also
/// crosses a physical interface and would count twice, and AirDrop's
/// `awdl0` and `llw0`.
public struct InterfaceFilter: Sendable {
	public init() {}

	/// Whether this interface's traffic counts.
	public func includes(_ interface: InterfaceCounters) -> Bool {
		interface.isActive && !interface.isLoopback
			&& interface.name.hasPrefix("en")
	}
}

/// Turns successive readings of the interface counters into speeds.
///
/// Give it a reading with the time it was taken, and it returns the speed
/// since the last one. Speeds divide by the time that actually passed, so a
/// late timer or a sleep doesn't inflate them.
public struct TrafficSampler: Sendable {
	private struct Reading: Sendable {
		var counters: [String: ByteTotals]
		var time: ContinuousClock.Instant
	}

	private let filter: InterfaceFilter
	private var last: Reading?

	/// Bytes received and sent on the counted interfaces since the first
	/// reading.
	public private(set) var totals = ByteTotals()

	public init(filter: InterfaceFilter = InterfaceFilter()) {
		self.filter = filter
	}

	/// Adds a reading, and returns the speed since the last one.
	///
	/// Returns `nil` for the first reading, and the first after a
	/// ``reset()``. An interface that's new, or whose counters went
	/// backwards because it was recreated, adds nothing until the next
	/// reading.
	public mutating func add(
		_ interfaces: [InterfaceCounters],
		at time: ContinuousClock.Instant
	) -> Throughput? {
		var counters: [String: ByteTotals] = [:]
		for interface in interfaces where filter.includes(interface) {
			counters[interface.name] = ByteTotals(
				received: interface.receivedBytes,
				sent: interface.sentBytes
			)
		}
		let reading = Reading(counters: counters, time: time)
		defer { last = reading }
		guard let last else { return nil }

		let elapsed = last.time.duration(to: time) / .seconds(1)
		guard elapsed > 0 else { return nil }

		var delta = ByteTotals()
		for (name, now) in counters {
			guard let before = last.counters[name] else { continue }
			delta.received += now.received.subtractingClamped(before.received)
			delta.sent += now.sent.subtractingClamped(before.sent)
		}
		totals.received += delta.received
		totals.sent += delta.sent
		return Throughput(
			download: Double(delta.received) / elapsed,
			upload: Double(delta.sent) / elapsed
		)
	}

	/// Forgets the last reading, so the next one starts afresh.
	///
	/// Call it after the Mac wakes, so a reading from before the sleep isn't
	/// compared with one after it. Totals are kept.
	public mutating func reset() {
		last = nil
	}
}

extension UInt64 {
	/// The difference, or zero when the counter went backwards.
	fileprivate func subtractingClamped(_ other: UInt64) -> UInt64 {
		self >= other ? self - other : 0
	}
}
