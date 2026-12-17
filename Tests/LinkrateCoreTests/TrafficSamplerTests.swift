import Testing

@testable import LinkrateCore

private let start = ContinuousClock.now

private func en0(received: UInt64, sent: UInt64) -> InterfaceCounters {
	InterfaceCounters(name: "en0", receivedBytes: received, sentBytes: sent)
}

@Suite("TrafficSampler")
struct TrafficSamplerTests {
	@Test("returns nothing for the first reading")
	func firstReading() {
		var sampler = TrafficSampler()
		#expect(sampler.add([en0(received: 100, sent: 50)], at: start) == nil)
	}

	@Test("divides by the time that actually passed")
	func dividesByElapsedTime() {
		var sampler = TrafficSampler()
		_ = sampler.add([en0(received: 0, sent: 0)], at: start)
		let speed = sampler.add(
			[en0(received: 3000, sent: 600)],
			at: start.advanced(by: .seconds(2))
		)
		#expect(speed == Throughput(download: 1500, upload: 300))
	}

	@Test("adds up every counted interface")
	func sumsInterfaces() {
		var sampler = TrafficSampler()
		let en7 = { (received: UInt64) in
			InterfaceCounters(name: "en7", receivedBytes: received, sentBytes: 0)
		}
		_ = sampler.add([en0(received: 0, sent: 0), en7(0)], at: start)
		let speed = sampler.add(
			[en0(received: 100, sent: 0), en7(200)],
			at: start.advanced(by: .seconds(1))
		)
		#expect(speed?.download == 300)
	}

	@Test("counts nothing when a counter goes backwards")
	func counterReset() {
		var sampler = TrafficSampler()
		_ = sampler.add([en0(received: 5000, sent: 5000)], at: start)
		let speed = sampler.add(
			[en0(received: 10, sent: 10)],
			at: start.advanced(by: .seconds(1))
		)
		#expect(speed == .zero)
	}

	@Test("counts a new interface from its second reading")
	func newInterface() {
		var sampler = TrafficSampler()
		_ = sampler.add([], at: start)
		let first = sampler.add(
			[en0(received: 9000, sent: 0)],
			at: start.advanced(by: .seconds(1))
		)
		let second = sampler.add(
			[en0(received: 9100, sent: 0)],
			at: start.advanced(by: .seconds(2))
		)
		#expect(first == .zero)
		#expect(second?.download == 100)
	}

	@Test("starts afresh after a reset, and keeps the totals")
	func reset() {
		var sampler = TrafficSampler()
		_ = sampler.add([en0(received: 0, sent: 0)], at: start)
		_ = sampler.add(
			[en0(received: 100, sent: 40)],
			at: start.advanced(by: .seconds(1))
		)
		sampler.reset()
		let afterReset = sampler.add(
			[en0(received: 900, sent: 900)],
			at: start.advanced(by: .seconds(600))
		)
		#expect(afterReset == nil)
		#expect(sampler.totals == ByteTotals(received: 100, sent: 40))
	}

	@Test("ignores interfaces the filter leaves out")
	func filter() {
		var sampler = TrafficSampler()
		let others = { (bytes: UInt64) in
			[
				InterfaceCounters(
					name: "lo0", isLoopback: true,
					receivedBytes: bytes, sentBytes: bytes
				),
				InterfaceCounters(
					name: "utun3", receivedBytes: bytes, sentBytes: bytes
				),
				InterfaceCounters(
					name: "en1", isActive: false,
					receivedBytes: bytes, sentBytes: bytes
				),
			]
		}
		_ = sampler.add(others(0), at: start)
		let speed = sampler.add(
			others(1000), at: start.advanced(by: .seconds(1))
		)
		#expect(speed == .zero)
	}
}

@Suite("InterfaceFilter")
struct InterfaceFilterTests {
	@Test(
		"counts physical interfaces only",
		arguments: [
			("en0", true), ("en5", true), ("lo0", false), ("utun0", false),
			("ipsec0", false), ("awdl0", false), ("llw0", false),
			("bridge0", false),
		]
	)
	func names(name: String, included: Bool) {
		let interface = InterfaceCounters(
			name: name, isLoopback: name == "lo0",
			receivedBytes: 0, sentBytes: 0
		)
		#expect(InterfaceFilter().includes(interface) == included)
	}
}

@Suite("ThroughputHistory")
struct ThroughputHistoryTests {
	@Test("keeps the newest speeds, oldest first")
	func dropsOldest() {
		var history = ThroughputHistory(capacity: 2)
		for download in [1.0, 2, 3] {
			history.append(Throughput(download: download, upload: 0))
		}
		#expect(history.samples.map(\.download) == [2, 3])
		#expect(history.peak == 3)
	}
}

@Suite("InterfaceCounterReader")
struct InterfaceCounterReaderTests {
	@Test("reads the loopback interface")
	func readsLoopback() throws {
		let interfaces = try InterfaceCounterReader.read()
		let loopback = try #require(interfaces.first { $0.name == "lo0" })
		#expect(loopback.isLoopback)
	}
}
