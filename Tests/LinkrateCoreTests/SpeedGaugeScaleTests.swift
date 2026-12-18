import Testing

@testable import LinkrateCore

@Suite("SpeedGaugeScale")
struct SpeedGaugeScaleTests {
	@Test(
		"is empty for no speed, or a speed that isn't one",
		arguments: [0, -5, Double.nan, Double.infinity]
	)
	func empty(bytesPerSecond: Double) {
		#expect(SpeedGaugeScale.fraction(bytesPerSecond: bytesPerSecond) == 0)
	}

	@Test("is full at 1 Gbps and stays full above it")
	func full() {
		#expect(SpeedGaugeScale.fraction(bytesPerSecond: 125_000_000) == 1)
		#expect(SpeedGaugeScale.fraction(bytesPerSecond: 500_000_000) == 1)
	}

	@Test(
		"spreads everyday speeds across the dial",
		arguments: [
			(1.0, 0.100), (10, 0.347), (100, 0.668), (500, 0.900),
		]
	)
	func logarithmic(megabits: Double, expected: Double) {
		let fraction = SpeedGaugeScale.fraction(
			bytesPerSecond: megabits * 1_000_000 / 8
		)
		#expect(abs(fraction - expected) < 0.001)
	}

	@Test("grows with the speed")
	func monotonic() {
		let speeds: [Double] = [1e3, 1e5, 1e6, 1e7, 1e8]
		let fractions = speeds.map {
			SpeedGaugeScale.fraction(bytesPerSecond: $0)
		}
		#expect(fractions == fractions.sorted())
		#expect(Set(fractions).count == fractions.count)
	}
}
