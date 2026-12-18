import CoreGraphics
import Testing

@testable import LinkrateCore

@Suite("SVGPath")
struct SVGPathTests {
	private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
		CGPoint(x: x, y: y)
	}

	@Test("reads an icon's absolute moves and lines")
	func absolute() {
		// Hugeicons' arrow-up-02 shaft.
		let path = SVGPath("M12 5.5V19")
		#expect(
			path?.segments == [
				.move(to: point(12, 5.5)), .line(to: point(12, 19)),
			])
	}

	@Test("reads an icon's curves")
	func iconCurves() {
		// Hugeicons' history ring: a move and four curves.
		let path = SVGPath(
			"M3.49902 14.9656C4.72475 18.4791 8.06749 21 11.999 21C16.9696 21 "
				+ "20.999 16.9706 20.999 12C20.999 7.02944 16.9696 3 11.999 3"
				+ "C8.29827 3 4.8984 5.6756 3.68943 8.5"
		)
		#expect(path?.segments.count == 5)
		#expect(
			path?.segments.first == .move(to: point(3.49902, 14.9656))
		)
		#expect(
			path?.segments.last
				== .curve(
					to: point(3.68943, 8.5),
					control1: point(8.29827, 3),
					control2: point(4.8984, 5.6756)
				)
		)
	}

	@Test("makes relative commands absolute")
	func relative() {
		let path = SVGPath("m1 2 l3 4 h1 v-1 z")
		#expect(
			path?.segments == [
				.move(to: point(1, 2)), .line(to: point(4, 6)),
				.line(to: point(5, 6)), .line(to: point(5, 5)), .close,
			]
		)
	}

	@Test("draws lines from the pairs after a move")
	func implicitLines() {
		let path = SVGPath("M0 0 10 0 10 10")
		#expect(
			path?.segments == [
				.move(to: point(0, 0)), .line(to: point(10, 0)),
				.line(to: point(10, 10)),
			]
		)
	}

	@Test("repeats a command for each set of numbers")
	func repeated() {
		let path = SVGPath("M0 0H1 2 3")
		#expect(path?.segments.count == 4)
		#expect(path?.segments.last == .line(to: point(3, 0)))
	}

	@Test("mirrors the last control point for a smooth curve")
	func smoothCurve() {
		let path = SVGPath("M0 0C1 1 2 1 3 0S5 -1 6 0")
		#expect(
			path?.segments.last
				== .curve(
					to: point(6, 0), control1: point(4, -1), control2: point(5, -1))
		)
	}

	@Test("starts a smooth curve at the current point after a line")
	func smoothAfterLine() {
		let path = SVGPath("M0 0L2 0S3 1 4 0")
		#expect(
			path?.segments.last
				== .curve(
					to: point(4, 0), control1: point(2, 0), control2: point(3, 1))
		)
	}

	@Test("reads quadratic curves, smooth ones too")
	func quadCurves() {
		let path = SVGPath("M0 0Q1 1 2 0T4 0")
		#expect(
			path?.segments == [
				.move(to: point(0, 0)),
				.quadCurve(to: point(2, 0), control: point(1, 1)),
				.quadCurve(to: point(4, 0), control: point(3, -1)),
			]
		)
	}

	@Test("goes back to the start of the outline after closing it")
	func afterClose() {
		let path = SVGPath("M1 1L5 1Zl1 0")
		#expect(path?.segments.last == .line(to: point(2, 1)))
	}

	@Test("reads numbers that run together, and exponents")
	func compactNumbers() {
		#expect(
			SVGPath("M1.5.5L-1-2")?.segments == [
				.move(to: point(1.5, 0.5)), .line(to: point(-1, -2)),
			]
		)
		#expect(
			SVGPath("M1e1,2E-1")?.segments == [.move(to: point(10, 0.2))]
		)
	}

	@Test(
		"is nil for data it can't read",
		arguments: [
			"", "  ", "0 0", "M0", "M0 0 X", "M0 0A1 1 0 0 1 2 2", "M0 0Z 1",
		]
	)
	func unreadable(data: String) {
		#expect(SVGPath(data) == nil)
	}
}
