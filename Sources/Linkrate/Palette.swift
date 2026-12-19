import SwiftUI

/// The colours Linkrate shares with effetch, effetch-query and Session kit.
///
/// A cool ink-and-paper palette with one accent. Lime marks only what's
/// live or current, at its exact value: never tinted, faded or blended.
/// Secondary text is steel, never a dimmed paper, and structure comes from
/// rule-grey hairlines rather than cards or shadows. The panel and the
/// settings window are dark, as the sites are.
enum Palette {
	/// Signal Lime, the one accent.
	static let lime = Color(rgb: 0xD5F70D)
	/// The ground.
	static let ink = Color(rgb: 0x16171D)
	/// Primary text.
	static let paper = Color(rgb: 0xECEDF1)
	/// Secondary text.
	static let steel = Color(rgb: 0x8A8D99)
	/// Hairline rules.
	static let rule = Color(rgb: 0x2A2C36)
}

extension Color {
	fileprivate init(rgb: UInt32) {
		self.init(
			.sRGB,
			red: Double((rgb >> 16) & 0xFF) / 255,
			green: Double((rgb >> 8) & 0xFF) / 255,
			blue: Double(rgb & 0xFF) / 255
		)
	}
}

/// A 1-point hairline in rule grey, across or down.
struct Hairline: View {
	var axis: Axis = .horizontal

	var body: some View {
		Rectangle()
			.fill(Palette.rule)
			.frame(
				width: axis == .vertical ? 1 : nil,
				height: axis == .horizontal ? 1 : nil
			)
			.accessibilityHidden(true)
	}
}

extension View {
	/// Sets the view on a small ink tile, the one behind Linkrate's mark.
	///
	/// It has a rule-grey hairline border and a faint light along its top
	/// edge. Sections use `glassCard()` instead.
	func surface(cornerRadius: CGFloat) -> some View {
		let shape = RoundedRectangle(cornerRadius: cornerRadius)
		return background {
			shape.fill(Palette.ink.opacity(0.55))
		}
		.overlay {
			shape.strokeBorder(Palette.rule, lineWidth: 1)
		}
		.overlay {
			shape.strokeBorder(
				LinearGradient(
					colors: [Palette.paper.opacity(0.09), .clear],
					startPoint: .top,
					endPoint: .center
				),
				lineWidth: 1
			)
		}
	}
}
