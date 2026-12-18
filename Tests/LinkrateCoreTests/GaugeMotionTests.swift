import Testing

@testable import LinkrateCore

@Suite("GaugeMotion")
struct GaugeMotionTests {
	private let start = ContinuousClock.now

	/// Steps the motion at 60 frames a second for `seconds`, from `offset`
	/// seconds after `start`, and returns every frame.
	private func run(
		_ motion: inout GaugeMotion, for seconds: Double, from offset: Double = 0
	) -> [GaugeMotion.Frame] {
		let count = Int(seconds * 60)
		return (0...count).map { index in
			motion.frame(at: start + .seconds(offset + Double(index) / 60))
		}
	}

	@Test("starts at rest where it's told")
	func startsAtRest() {
		var motion = GaugeMotion(fraction: 0.4, colorMix: 1, activity: 1)
		motion.aim(fraction: 0.4, colorMix: 1, activity: 1)
		let frame = motion.frame(at: start)
		#expect(frame.fraction == 0.4)
		#expect(frame.colorMix == 1)
		#expect(frame.activity == 1)
		#expect(motion.isAtRest)
	}

	@Test("swings a little past a reading, then settles on it within a second")
	func needleSettles() {
		var motion = GaugeMotion()
		motion.aim(fraction: 0.6, colorMix: 0, activity: 1)
		let frames = run(&motion, for: 1.2)
		let highest = frames.map(\.fraction).max() ?? 0
		#expect(highest > 0.6)
		#expect(highest < 0.65)
		#expect(frames.last?.fraction == 0.6)
		#expect(motion.isAtRest)
	}

	@Test("eases without passing a reading under Reduce Motion")
	func reducedNeedle() {
		var motion = GaugeMotion(reducesMotion: true)
		motion.aim(fraction: 0.6, colorMix: 0, activity: 0)
		let frames = run(&motion, for: 0.6)
		#expect(frames.allSatisfy { $0.fraction <= 0.6 })
		#expect(frames.last?.fraction == 0.6)
	}

	@Test("moves on from where it was after a long pause, rather than jumping")
	func longPause() {
		var motion = GaugeMotion()
		_ = motion.frame(at: start)
		motion.aim(fraction: 1, colorMix: 0, activity: 0)
		let frame = motion.frame(at: start + .seconds(30))
		#expect(frame.fraction < 0.2)
		#expect(!motion.isAtRest)
	}

	@Test("pulses at a reading and fades within a second")
	func pulse() {
		var motion = GaugeMotion()
		_ = motion.frame(at: start)
		motion.noteReading(at: start)
		#expect(motion.frame(at: start).pulse == 1)
		#expect(!motion.isAtRest)
		let later = motion.frame(at: start + .milliseconds(900))
		#expect(later.pulse == 0)
		#expect(motion.isAtRest)
	}

	@Test("sweeps the ticks up to full and back down when it appears")
	func sweep() {
		var motion = GaugeMotion()
		motion.noteAppearance(at: start)
		let sweeps = run(&motion, for: 1.6).map(\.sweep)
		#expect(sweeps.first == 0)
		#expect(sweeps.max() == 1)
		#expect(sweeps.last == 0)
		#expect(motion.isAtRest)
	}

	@Test("spreads a ring when a test finishes, then clears it")
	func flash() {
		var motion = GaugeMotion()
		motion.noteFinish(at: start)
		let flashes = run(&motion, for: 1.2).map(\.flash)
		let spreading = flashes.filter { $0 > 0 }
		#expect(spreading == spreading.sorted())
		#expect(spreading.contains { $0 > 0.9 })
		#expect(flashes.last == 0)
		#expect(motion.isAtRest)
	}

	@Test("isn't at rest while an effect waits for its first frame")
	func pendingEffect() {
		var motion = GaugeMotion()
		_ = motion.frame(at: start)
		#expect(motion.isAtRest)
		motion.noteReading(at: start + .seconds(5))
		#expect(!motion.isAtRest)
	}

	@Test("plays no effects under Reduce Motion")
	func reducedEffects() {
		var motion = GaugeMotion(reducesMotion: true)
		motion.noteReading(at: start)
		motion.noteAppearance(at: start)
		motion.noteFinish(at: start)
		let frame = motion.frame(at: start + .milliseconds(300))
		#expect(frame.pulse == 0)
		#expect(frame.sweep == 0)
		#expect(frame.flash == 0)
		#expect(motion.isAtRest)
	}

	@Test("eases the colour and the running effects")
	func colourAndActivity() {
		var motion = GaugeMotion()
		motion.aim(fraction: 0, colorMix: 1, activity: 1)
		let frames = run(&motion, for: 1.5)
		#expect(frames[6].colorMix > 0)
		#expect(frames[6].colorMix < 1)
		#expect(frames.last?.colorMix == 1)
		#expect(frames.last?.activity == 1)
	}
}
