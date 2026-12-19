import Foundation
import Testing

@testable import LinkrateCore

private let posix = Locale(identifier: "en_US_POSIX")

@Suite("QuantityFormatter")
struct QuantityFormatterTests {
	@Test(
		"formats speeds in bytes",
		arguments: [
			(0.0, "0 B/s"), (512, "512 B/s"), (999, "999 B/s"),
			(999.6, "1.0 KB/s"), (1_500, "1.5 KB/s"), (12_345, "12.3 KB/s"),
			(99_960, "100 KB/s"), (123_456, "123 KB/s"),
			(999_600, "1.0 MB/s"), (45_600_000, "45.6 MB/s"),
			(2_500_000_000, "2.5 GB/s"),
		]
	)
	func bytes(bytesPerSecond: Double, expected: String) {
		let text = QuantityFormatter.rate(
			bytesPerSecond: bytesPerSecond, unit: .bytes, locale: posix
		)
		#expect(text.description == expected)
	}

	@Test(
		"formats speeds in bits",
		arguments: [
			(0.0, "0 bps"), (100, "800 bps"), (125_000, "1.0 Mbps"),
			(12_500_000, "100 Mbps"), (125_000_000, "1.0 Gbps"),
		]
	)
	func bits(bytesPerSecond: Double, expected: String) {
		let text = QuantityFormatter.rate(
			bytesPerSecond: bytesPerSecond, unit: .bits, locale: posix
		)
		#expect(text.description == expected)
	}

	@Test(
		"never shows more than four characters",
		arguments: stride(from: 0.0, through: 12, by: 0.01).map {
			pow(10, $0)
		}
	)
	func width(bytesPerSecond: Double) {
		let text = QuantityFormatter.rate(
			bytesPerSecond: bytesPerSecond, unit: .bytes, locale: posix
		)
		#expect(text.value.count <= 4)
	}

	@Test("treats nonsense as zero")
	func nonsense() {
		for value in [-5, .nan, .infinity] {
			let text = QuantityFormatter.rate(
				bytesPerSecond: value, unit: .bytes, locale: posix
			)
			#expect(text.description == "0 B/s")
		}
	}

	@Test("formats sizes")
	func sizes() {
		let text = QuantityFormatter.size(bytes: 1_234_567_890, locale: posix)
		#expect(text.description == "1.2 GB")
	}

	@Test("uses the locale's decimal separator")
	func locale() {
		let text = QuantityFormatter.rate(
			bytesPerSecond: 1_500, unit: .bytes,
			locale: Locale(identifier: "fr_FR")
		)
		#expect(text.value == "1,5")
	}

	@Test(
		"formats round trips",
		arguments: [
			(0.0, "0.0 ms"), (1.94, "1.9 ms"), (9.96, "10 ms"), (151.66, "152 ms"),
			(999.4, "999 ms"), (999.6, "1.00 s"), (1_021.3, "1.02 s"),
			(9_994, "9.99 s"), (12_345, "12.3 s"),
		]
	)
	func latency(milliseconds: Double, expected: String) {
		let text = QuantityFormatter.latency(
			.milliseconds(milliseconds), locale: posix
		)
		#expect(text.description == expected)
	}

	@Test("formats round trips with the locale's decimal separator")
	func latencyLocale() {
		let text = QuantityFormatter.latency(
			.milliseconds(1_021.3), locale: Locale(identifier: "fr_FR")
		)
		#expect(text.description == "1,02 s")
	}
}
