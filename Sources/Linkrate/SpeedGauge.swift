import SwiftUI

/// What the speed test's dial shows: the test's stage, the speed as a
/// share of the dial, and the readings so far.
struct GaugeState: Equatable {
	enum Phase {
		case ready, latency, measuring, finished, failed
	}

	var phase: Phase
	/// How full the dial is, from 0 to 1.
	var fraction: Double
	/// Which way the speed goes: download is lime, upload paper.
	var direction: Direction
	/// How many readings the test has had, so the dial can mark each one.
	var readings: Int

	var isRunning: Bool { phase == .latency || phase == .measuring }
}

/// A round dial for a speed, around a raised face that holds `content`.
///
/// The dial sweeps 270 degrees, from the bottom left round to the bottom
/// right. The GPU draws it where it can (`MetalGauge`), with depth, light
/// and motion; elsewhere SwiftUI draws a flat one.
struct SpeedGauge<Content: View>: View {
	let state: GaugeState
	/// How wide the dial is, in points.
	let diameter: CGFloat
	/// Whether the dial sweeps its ticks as it first appears.
	let introduces: Bool
	let content: Content
	@Environment(\.gaugeGraphics) private var graphics

	/// How far the GPU-drawn dial's glow and shadow reach past its edge.
	private static var bleed: CGFloat { 44 }

	init(
		state: GaugeState,
		diameter: CGFloat,
		introduces: Bool,
		@ViewBuilder content: () -> Content
	) {
		self.state = state
		self.diameter = diameter
		self.introduces = introduces
		self.content = content()
	}

	var body: some View {
		ZStack {
			if let graphics {
				MetalGauge(
					graphics: graphics,
					state: state,
					radius: diameter / 2,
					introduces: introduces
				)
				.frame(
					width: diameter + 2 * Self.bleed,
					height: diameter + 2 * Self.bleed
				)
				.padding(-Self.bleed)
				.allowsHitTesting(false)
				.accessibilityHidden(true)
			} else {
				FlatGauge(
					fraction: state.fraction,
					color: state.direction.color,
					diameter: diameter
				)
			}
			content
				.frame(width: diameter * 0.6, height: diameter * 0.6)
		}
		.frame(width: diameter, height: diameter)
	}
}

/// The dial drawn by SwiftUI, for a Mac whose GPU can't draw it: a ring
/// of ticks that light up to the value, a glowing arc and a knob riding
/// on it, around a raised face.
///
/// The value eases to each new reading, so it moves like a needle rather
/// than jumping a second at a time.
private struct FlatGauge: View {
	/// How full the dial is, from 0 to 1.
	let fraction: Double
	/// The colour of the lit ticks, the arc and the knob.
	let color: Color
	/// How wide the dial is, in points.
	///
	/// A fixed size rather than one read from the layout, so redrawing the
	/// dial as the speed changes never needs a layout pass.
	let diameter: CGFloat
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		let fraction = min(max(fraction, 0), 1)
		ZStack {
			TickRing(fraction: 1)
				.fill(Palette.paper.opacity(0.1))
			TickRing(fraction: fraction)
				.fill(
					AngularGradient(
						colors: [color.opacity(0.3), color],
						center: .center,
						startAngle: .degrees(Self.start),
						endAngle: .degrees(Self.start + Self.sweep)
					)
				)
			arc(fraction: fraction)
			Knob(fraction: fraction, color: color, diameter: diameter)
				.opacity(fraction > 0.005 ? 1 : 0)
			face
		}
		.frame(width: diameter, height: diameter)
		// Settles in well under the second between readings. A longer
		// animation never comes to rest during a test, and each frame
		// redraws the dial on the CPU: a 0.8 s spring kept a core 45% busy.
		.animation(
			reduceMotion
				? .easeOut(duration: 0.2)
				: .timingCurve(0.23, 1, 0.32, 1, duration: 0.3),
			value: fraction
		)
		.animation(.easeInOut(duration: 0.6), value: color)
	}

	private static var start: Double { SpeedGaugeAngles.start }
	private static var sweep: Double { SpeedGaugeAngles.sweep }

	private func arc(fraction: Double) -> some View {
		let inset = diameter * 0.1
		let arc = Circle()
			.trim(from: 0, to: fraction * Self.sweep / 360)
			.stroke(
				AngularGradient(
					colors: [color.opacity(0.15), color],
					center: .center,
					startAngle: .degrees(0),
					endAngle: .degrees(fraction * Self.sweep)
				),
				style: StrokeStyle(lineWidth: 3, lineCap: .round)
			)
			.rotationEffect(.degrees(Self.start))
			.padding(inset)
		// A blurred copy under the arc: the soft glow of a lit dial.
		return ZStack {
			arc.blur(radius: 6).opacity(0.7)
			arc
		}
		// A zero-length arc still draws its round caps as a dot.
		.opacity(fraction > 0.005 ? 1 : 0)
	}

	private var face: some View {
		let size = diameter * 0.6
		return ZStack {
			Circle()
				.fill(
					RadialGradient(
						colors: [Color(white: 0.17), Palette.ink],
						center: UnitPoint(x: 0.5, y: 0.2),
						startRadius: 0,
						endRadius: size * 0.75
					)
				)
				.shadow(color: .black.opacity(0.45), radius: 24, y: 12)
			Circle()
				.strokeBorder(
					LinearGradient(
						colors: [
							Palette.paper.opacity(0.16), Palette.paper.opacity(0.03),
						],
						startPoint: .top,
						endPoint: .bottom
					),
					lineWidth: 1
				)
		}
		.frame(width: size, height: size)
	}
}

/// The dial's ticks, up to `fraction` of the way round.
///
/// A shape, so that SwiftUI animates `fraction` and the ticks light one
/// after another as the value rises.
private struct TickRing: Shape {
	var fraction: Double
	private let count = 54

	var animatableData: Double {
		get { fraction }
		set { fraction = newValue }
	}

	func path(in rect: CGRect) -> Path {
		let center = CGPoint(x: rect.midX, y: rect.midY)
		let radius = min(rect.width, rect.height) / 2
		let outer = radius - 1
		let inner = radius * 0.86
		let width = max(radius * 0.022, 2)
		var path = Path()
		guard fraction > 0.001 else { return path }
		for index in 0..<count {
			let position = Double(index) / Double(count - 1)
			guard position <= fraction + 0.0001 else { break }
			let angle = Angle.degrees(
				SpeedGaugeAngles.start + SpeedGaugeAngles.sweep * position
			).radians
			let direction = CGVector(dx: cos(angle), dy: sin(angle))
			let start = CGPoint(
				x: center.x + direction.dx * inner,
				y: center.y + direction.dy * inner
			)
			let end = CGPoint(
				x: center.x + direction.dx * outer,
				y: center.y + direction.dy * outer
			)
			var tick = Path()
			tick.move(to: start)
			tick.addLine(to: end)
			path.addPath(
				tick.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round))
			)
		}
		return path
	}
}

/// The knob at the end of the lit arc: a paper dot with a ring in the
/// dial's colour.
///
/// It sits at the top of the dial and turns round the centre, so an
/// animated value carries it along the arc rather than straight across.
private struct Knob: View {
	let fraction: Double
	let color: Color
	let diameter: CGFloat

	var body: some View {
		let radius = diameter / 2 - diameter * 0.1
		Circle()
			.fill(Palette.paper)
			.frame(width: 10, height: 10)
			.overlay { Circle().strokeBorder(color, lineWidth: 3).padding(-3) }
			.shadow(color: color.opacity(0.8), radius: 8)
			.offset(y: -radius)
			// From the top, a quarter turn back to three o'clock, then on to
			// the dial's start and as far round as the value.
			.rotationEffect(
				.degrees(
					90 + SpeedGaugeAngles.start + SpeedGaugeAngles.sweep * fraction
				)
			)
			.frame(width: diameter, height: diameter)
	}
}

/// Where the dial starts, and how far round it goes, in degrees clockwise
/// from three o'clock.
private enum SpeedGaugeAngles {
	static let start: Double = 135
	static let sweep: Double = 270
}
