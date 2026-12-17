import CoreGraphics
import Testing

@testable import LinkrateCore

/// A 1512-point-wide MacBook screen whose notch spans 662 to 850.
private let notched = MenuBarSpace(
	leftArea: CGRect(x: 0, y: 945, width: 662, height: 37),
	rightArea: CGRect(x: 850, y: 945, width: 662, height: 37)
)

private func item(x: CGFloat, width: CGFloat = 81) -> CGRect {
	CGRect(x: x, y: 950, width: width, height: 24)
}

@Suite("MenuBarSpace")
struct MenuBarSpaceTests {
	@Test("shows an item right of the notch")
	func rightOfNotch() {
		#expect(!notched.hides(item(x: 900)))
	}

	@Test("hides an item that reaches under the notch")
	func underNotch() {
		#expect(notched.hides(item(x: 800)))
		#expect(notched.hides(item(x: 700)))
		#expect(notched.hides(item(x: 620)))
	}

	@Test("allows a point of rounding at the edge")
	func rounding() {
		#expect(!notched.hides(item(x: 849.5)))
	}

	@Test("never hides anything without a notch")
	func noNotch() {
		let plain = MenuBarSpace(leftArea: .zero, rightArea: .zero)
		#expect(!plain.hasNotch)
		#expect(!plain.hides(item(x: 700)))
	}
}
