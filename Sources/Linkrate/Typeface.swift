import SwiftUI

extension Font {
	/// SF Pro, the system font, at a size and weight.
	///
	/// The weight is on the 100 to 900 scale fonts use, and becomes the
	/// nearest system weight. Digits are tabular, so a figure that changes
	/// every second keeps its width.
	static func typeface(size: CGFloat, weight: Double = 400) -> Font {
		.system(size: size, weight: Font.Weight(weight)).monospacedDigit()
	}

	/// The small label face.
	static let label = Font.typeface(size: 11)
}

extension Font.Weight {
	/// The system weight nearest to a weight on the 100 to 900 scale.
	fileprivate init(_ weight: Double) {
		switch weight {
		case ..<150: self = .ultraLight
		case ..<250: self = .thin
		case ..<350: self = .light
		case ..<450: self = .regular
		case ..<550: self = .medium
		case ..<650: self = .semibold
		case ..<750: self = .bold
		case ..<850: self = .heavy
		default: self = .black
		}
	}
}

extension View {
	/// Lets a figure's digits roll to each new value, drawn on the GPU.
	///
	/// The roll runs in whatever animation the change comes with; with
	/// none, the digits swap. Under Reduce Motion they fade instead.
	///
	/// SwiftUI otherwise blurs rolling digits on the CPU, on every frame of
	/// every roll.
	func rollingDigits() -> some View {
		modifier(RollingDigits())
	}
}

private struct RollingDigits: ViewModifier {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	/// Room for the blur round the digits, in points.
	private let margin: CGFloat = 24

	func body(content: Content) -> some View {
		content
			.contentTransition(reduceMotion ? .opacity : .numericText())
			// The group draws only inside its frame, so the margin keeps the
			// blur from being cut off; it's taken back so the layout doesn't
			// move.
			.padding(.vertical, margin)
			.padding(.horizontal, margin / 2)
			.drawingGroup()
			.padding(.vertical, -margin)
			.padding(.horizontal, -margin / 2)
	}
}
