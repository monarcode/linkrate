import Foundation

/// Where a speed sits on the speed test's dial, from 0 (empty) to 1 (full).
///
/// The scale is logarithmic, as speed test dials are: a slow line and a
/// gigabit one both land somewhere readable, rather than one pinned to the
/// start. 1 Mbps is a tenth of the way round, 100 Mbps two thirds, and the
/// dial is full at 1 Gbps; anything faster stays full.
public enum SpeedGaugeScale {
	/// The speed at which the dial is full: 1 Gbps, in bytes per second.
	public static let fullScale: Double = 125_000_000

	/// The share of the dial a speed fills, from 0 to 1.
	///
	/// Negative, zero and non-finite speeds are 0.
	public static func fraction(bytesPerSecond: Double) -> Double {
		guard bytesPerSecond.isFinite, bytesPerSecond > 0 else { return 0 }
		let megabits = bytesPerSecond * 8 / 1_000_000
		let full = fullScale * 8 / 1_000_000
		return min(log10(1 + megabits) / log10(1 + full), 1)
	}
}
