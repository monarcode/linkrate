import SwiftUI

/// The app window's backdrop: ink, with soft lime light pooled behind the
/// dial and fading to ink at the edges, sidebar included.
///
/// Lime is the only colour in it. It's a mesh gradient on macOS 15 and
/// later, and blurred glows before that. `energy`, from 0 to 1, sets how
/// bright the light is. The light
/// drifts only while `isLive`, which a running test sets: Linkrate is open
/// all day, and a backdrop that never stopped would spend power for
/// nothing. With Reduce Motion on, it stays still.
struct Aura: View {
	var energy: Double = 0.5
	var isLive = false
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		ZStack {
			Palette.ink
			if isLive && !reduceMotion {
				TimelineView(.animation(minimumInterval: 1 / 30)) { context in
					field(time: context.date.timeIntervalSinceReferenceDate)
				}
			} else {
				field(time: 0)
			}
		}
		.animation(.easeInOut(duration: 1.2), value: energy)
		.ignoresSafeArea()
		.accessibilityHidden(true)
	}

	@ViewBuilder
	private func field(time: Double) -> some View {
		if #available(macOS 15, *) {
			MeshField(time: Float(time), energy: energy)
		} else {
			GlowField(time: time, energy: energy)
		}
	}
}

/// The aura as a 3×3 mesh: lime brightest at the middle left, where the
/// gauge sits, a fainter haze along the top right and the bottom, and ink
/// down the left edge and in the corners.
@available(macOS 15, *)
private struct MeshField: View {
	let time: Float
	let energy: Double

	var body: some View {
		let e = energy
		MeshGradient(
			width: 3,
			height: 3,
			points: [
				[0, 0], [0.5 + drift(0, 0.06), 0], [1, 0],
				[0, 0.5 + drift(1.3, 0.06)],
				[0.42 + drift(2.1, 0.07), 0.55 + drift(0.7, 0.06)],
				[1, 0.45 + drift(2.9, 0.06)],
				[0, 1], [0.55 + drift(4.2, 0.06), 1], [1, 1],
			],
			colors: [
				Palette.ink,
				Palette.lime.opacity(0.1 * e),
				Palette.lime.opacity(0.06 * e),
				Palette.ink,
				Palette.lime.opacity(0.42 * e),
				Palette.lime.opacity(0.12 * e),
				Palette.ink,
				Palette.lime.opacity(0.18 * e),
				Palette.ink,
			],
			background: Palette.ink
		)
	}

	/// A slow sway for a mesh point: at most `amount` of the window, about
	/// one cycle every 18 seconds.
	private func drift(_ phase: Float, _ amount: Float) -> Float {
		sin(time * 0.35 + phase) * amount
	}
}

/// The aura before macOS 15, which has no mesh gradients: three blurred
/// lime glows where the mesh puts its light.
private struct GlowField: View {
	let time: Double
	let energy: Double

	var body: some View {
		GeometryReader { geometry in
			let size = geometry.size
			let sway = CGFloat(sin(time * 0.35)) * 24
			ZStack {
				glow(
					opacity: 0.1,
					at: CGPoint(x: size.width * 0.9, y: size.height * 0.05),
					diameter: 520
				)
				glow(
					opacity: 0.16,
					at: CGPoint(x: size.width * 0.55, y: size.height * 0.98),
					diameter: 560
				)
				glow(
					opacity: 0.4,
					at: CGPoint(x: size.width * 0.42 + sway, y: size.height * 0.55),
					diameter: 420
				)
			}
		}
	}

	private func glow(
		opacity: Double,
		at point: CGPoint,
		diameter: CGFloat
	) -> some View {
		Circle()
			.fill(Palette.lime.opacity(opacity * energy))
			.frame(width: diameter, height: diameter)
			.blur(radius: diameter * 0.3)
			.position(point)
	}
}

extension View {
	/// Sets the view on a frosted card, the app window's one container: the
	/// aura shows through, blurred, with a hairline edge and a faint light
	/// along the top.
	///
	/// Liquid Glass on macOS 26 and later, a blurred material before it.
	/// The window keeps one corner scale: cards 20, sidebar rows 10,
	/// buttons capsules or circles.
	func glassCard(cornerRadius: CGFloat = 20) -> some View {
		modifier(GlassCard(cornerRadius: cornerRadius))
	}
}

private struct GlassCard: ViewModifier {
	let cornerRadius: CGFloat
	@Environment(\.usesGlass) private var usesGlass

	func body(content: Content) -> some View {
		let shape = RoundedRectangle(
			cornerRadius: cornerRadius, style: .continuous
		)
		frosted(content, in: shape)
			.overlay {
				shape.strokeBorder(Palette.paper.opacity(0.07), lineWidth: 1)
			}
			.overlay {
				shape.strokeBorder(
					LinearGradient(
						colors: [Palette.paper.opacity(0.12), .clear],
						startPoint: .top,
						endPoint: .center
					),
					lineWidth: 1
				)
			}
	}

	@ViewBuilder
	private func frosted(
		_ content: Content,
		in shape: RoundedRectangle
	) -> some View {
		if #available(macOS 26, *), usesGlass {
			// Liquid Glass lightens what's behind it, tint or not, so the
			// ink that makes a card read dark is a fill drawn over the
			// glass: the card stays ink over the aura rather than taking on
			// its lime, and the glass shows at the edge.
			content
				.background { shape.fill(Palette.ink.opacity(0.75)) }
				.glassEffect(.regular, in: shape)
		} else if usesGlass {
			content.background {
				shape.fill(.ultraThinMaterial)
					.overlay { shape.fill(Palette.ink.opacity(0.75)) }
			}
		} else {
			// Offline renders leave materials out: a plain ink fill.
			content.background { shape.fill(Palette.ink.opacity(0.8)) }
		}
	}
}
