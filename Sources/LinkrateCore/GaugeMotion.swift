import Foundation

/// How the speed test's dial moves: its needle, its colour, and the brief
/// effects that mark a moment.
///
/// The needle follows a spring to each new speed, so it swings to a
/// reading and settles rather than jumping a second at a time. The colour
/// and the running effects ease in and out. Three moments get an effect
/// of their own: a reading arriving (a pulse at the needle), the dial
/// appearing (its ticks sweep up and back, as an instrument checks
/// itself), and a test finishing (a ring of light).
///
/// With Reduce Motion on, the needle eases without swinging past, and
/// the sweep, the pulse and the ring don't play.
///
/// Times are `ContinuousClock` instants, so a test can step it without
/// waiting.
public struct GaugeMotion: Sendable {
	/// Where everything stands at one moment.
	public struct Frame: Sendable, Equatable {
		/// Where the needle is, from 0 (empty) to 1 (full).
		///
		/// It can pass its target a little on the way.
		public var fraction: Double
		/// From the download colour, 0, to the upload colour, 1.
		public var colorMix: Double
		/// How strongly the running effects show, from 0 to 1.
		public var activity: Double
		/// A reading's pulse at the needle: 1 as it arrives, fading to 0.
		public var pulse: Double
		/// How far the appearing sweep has lit the ticks, from 0 to 1.
		public var sweep: Double
		/// How far the finishing ring has spread, from 0 to 1; 0 when
		/// there's none.
		public var flash: Double
	}

	/// Whether Reduce Motion is on.
	public var reducesMotion: Bool {
		didSet {
			needle = Self.needle(from: needle, reducesMotion: reducesMotion)
		}
	}

	private var needle: Spring
	private var color: Spring
	private var activity: Spring
	private var lastFrame: ContinuousClock.Instant?
	private var readingTime: ContinuousClock.Instant?
	private var appearanceTime: ContinuousClock.Instant?
	private var finishTime: ContinuousClock.Instant?
	private var now: ContinuousClock.Instant?

	/// How long a reading's pulse lasts.
	static let pulseDuration: Duration = .milliseconds(800)
	/// How long the appearing sweep takes, up and back.
	static let sweepDuration: Duration = .milliseconds(1500)
	/// How long the finishing ring takes to spread and fade.
	static let flashDuration: Duration = .milliseconds(1100)
	/// The longest step a frame takes, so a needle that waited while
	/// nothing drew moves on from where it was rather than jumping.
	static let longestStep = 1.0 / 30

	/// A dial at rest: its needle at `fraction`, its colour and its running
	/// effects where they're given.
	public init(
		fraction: Double = 0,
		colorMix: Double = 0,
		activity: Double = 0,
		reducesMotion: Bool = false
	) {
		self.reducesMotion = reducesMotion
		color = Spring(value: colorMix, response: 0.5, dampingRatio: 1)
		self.activity = Spring(value: activity, response: 0.6, dampingRatio: 1)
		needle = Self.needle(
			from: Spring(value: fraction, response: 1, dampingRatio: 1),
			reducesMotion: reducesMotion
		)
	}

	/// Sets where the dial is heading: how full, which colour, and whether
	/// the running effects show.
	public mutating func aim(
		fraction: Double, colorMix: Double, activity: Double
	) {
		needle.target = fraction
		color.target = colorMix
		self.activity.target = activity
	}

	/// Marks a reading arriving, which pulses the needle.
	public mutating func noteReading(at time: ContinuousClock.Instant) {
		guard !reducesMotion else { return }
		readingTime = time
	}

	/// Marks the dial appearing, which sweeps its ticks.
	public mutating func noteAppearance(at time: ContinuousClock.Instant) {
		guard !reducesMotion else { return }
		appearanceTime = time
	}

	/// Marks a test finishing, which spreads a ring of light.
	public mutating func noteFinish(at time: ContinuousClock.Instant) {
		guard !reducesMotion else { return }
		finishTime = time
	}

	/// Moves everything on to `time` and says where it stands.
	public mutating func frame(at time: ContinuousClock.Instant) -> Frame {
		let step = lastFrame.map {
			min(($0.duration(to: time)).seconds, Self.longestStep)
		}
		if let step, step > 0 {
			needle.advance(by: step)
			color.advance(by: step)
			activity.advance(by: step)
		}
		lastFrame = time
		now = time
		return Frame(
			fraction: needle.value,
			colorMix: color.value,
			activity: activity.value,
			pulse: progress(since: readingTime, over: Self.pulseDuration).map {
				exp(-$0 * 5)
			} ?? 0,
			sweep: progress(since: appearanceTime, over: Self.sweepDuration).map(
				Self.sweep
			) ?? 0,
			flash: progress(since: finishTime, over: Self.flashDuration) ?? 0
		)
	}

	/// Whether nothing would change in the next frame: every value has
	/// settled and no effect is playing, as of the last frame.
	public var isAtRest: Bool {
		needle.isSettled && color.isSettled && activity.isSettled
			&& progress(since: readingTime, over: Self.pulseDuration) == nil
			&& progress(since: appearanceTime, over: Self.sweepDuration) == nil
			&& progress(since: finishTime, over: Self.flashDuration) == nil
	}

	/// How far through an effect is at the last frame, from 0 to 1, or `nil`
	/// when it isn't playing.
	///
	/// An effect marked after the last frame counts as playing from its
	/// start, so the dial isn't at rest while it waits for its next frame.
	private func progress(
		since start: ContinuousClock.Instant?, over duration: Duration
	) -> Double? {
		guard let start else { return nil }
		guard let now else { return 0 }
		let elapsed = start.duration(to: now)
		guard elapsed < duration else { return nil }
		return max(elapsed.seconds, 0) / duration.seconds
	}

	/// The sweep's height through its run: up quickly, a beat at the top,
	/// then back down.
	private static func sweep(_ progress: Double) -> Double {
		let rise = 0.42
		let hold = 0.52
		if progress < rise {
			let x = progress / rise
			return 1 - pow(1 - x, 3)
		}
		if progress < hold { return 1 }
		let x = (progress - hold) / (1 - hold)
		return 1 - (x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2)
	}

	/// The needle's spring: a slight swing past each reading, or a plain
	/// ease with Reduce Motion.
	private static func needle(from spring: Spring, reducesMotion: Bool)
		-> Spring
	{
		var needle =
			reducesMotion
			? Spring(value: spring.value, response: 0.25, dampingRatio: 1)
			: Spring(value: spring.value, response: 0.55, dampingRatio: 0.72)
		needle.target = spring.target
		needle.velocity = reducesMotion ? 0 : spring.velocity
		return needle
	}
}

/// A value pulled toward a target by a damped spring.
struct Spring: Sendable {
	var value: Double
	var velocity = 0.0
	var target: Double
	private let stiffness: Double
	private let damping: Double

	/// `response` is roughly how long a swing takes, in seconds; a
	/// `dampingRatio` of 1 settles without passing the target, lower swings
	/// past.
	init(value: Double, response: Double, dampingRatio: Double) {
		self.value = value
		target = value
		stiffness = pow(2 * .pi / response, 2)
		damping = 2 * dampingRatio * stiffness.squareRoot()
	}

	var isSettled: Bool {
		abs(value - target) < 0.0005 && abs(velocity) < 0.005
	}

	mutating func advance(by seconds: Double) {
		// Small steps keep a stiff spring stable at any frame rate.
		let steps = max(Int((seconds * 240).rounded(.up)), 1)
		let step = seconds / Double(steps)
		for _ in 0..<steps {
			let acceleration =
				-stiffness * (value - target) - damping * velocity
			velocity += acceleration * step
			value += velocity * step
		}
		if isSettled {
			value = target
			velocity = 0
		}
	}
}

extension Duration {
	fileprivate var seconds: Double {
		let parts = components
		return Double(parts.seconds) + Double(parts.attoseconds) * 1e-18
	}
}
