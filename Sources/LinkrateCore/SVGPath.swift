import CoreGraphics

/// An outline read from SVG path data, as moves, lines and curves.
///
/// It reads the commands icon sets use: M, L, H, V, C, S, Q, T and Z, in
/// their absolute and relative forms. Every point it gives is absolute,
/// and the smooth curves (S and T) come back as plain curves with their
/// first control point worked out.
///
/// Returns `nil` for data it can't read: an arc (A), a stray character, a
/// command missing a number, or no outline at all.
public struct SVGPath: Sendable, Equatable {
	/// One step of the outline.
	public enum Segment: Sendable, Equatable {
		case move(to: CGPoint)
		case line(to: CGPoint)
		case quadCurve(to: CGPoint, control: CGPoint)
		case curve(to: CGPoint, control1: CGPoint, control2: CGPoint)
		/// A line back to where the outline last moved to.
		case close
	}

	/// The steps, in order.
	public let segments: [Segment]

	/// Reads path data, the value of an SVG `d` attribute.
	public init?(_ data: String) {
		var reader = Reader(data)
		var segments: [Segment] = []
		var current = CGPoint.zero
		var start = CGPoint.zero
		// The last curve's final control point, which S and T mirror.
		var lastCubicControl: CGPoint?
		var lastQuadControl: CGPoint?

		while var command = reader.command() {
			let isRelative = command >= UInt8(ascii: "a")
			command |= 0x20
			repeat {
				let origin = isRelative ? current : .zero
				var cubicControl: CGPoint?
				var quadControl: CGPoint?
				switch command {
				case UInt8(ascii: "m"):
					guard let point = reader.point(from: origin) else { return nil }
					segments.append(.move(to: point))
					current = point
					start = point
					// Pairs after a move are lines.
					command = UInt8(ascii: "l")
				case UInt8(ascii: "l"):
					guard let point = reader.point(from: origin) else { return nil }
					segments.append(.line(to: point))
					current = point
				case UInt8(ascii: "h"):
					guard let x = reader.number() else { return nil }
					current = CGPoint(x: origin.x + x, y: current.y)
					segments.append(.line(to: current))
				case UInt8(ascii: "v"):
					guard let y = reader.number() else { return nil }
					current = CGPoint(x: current.x, y: origin.y + y)
					segments.append(.line(to: current))
				case UInt8(ascii: "c"), UInt8(ascii: "s"):
					let control1: CGPoint
					if command == UInt8(ascii: "c") {
						guard let point = reader.point(from: origin) else {
							return nil
						}
						control1 = point
					} else {
						control1 = current.mirroring(lastCubicControl)
					}
					guard let control2 = reader.point(from: origin),
						let point = reader.point(from: origin)
					else { return nil }
					segments.append(
						.curve(to: point, control1: control1, control2: control2)
					)
					current = point
					cubicControl = control2
				case UInt8(ascii: "q"), UInt8(ascii: "t"):
					let control: CGPoint
					if command == UInt8(ascii: "q") {
						guard let point = reader.point(from: origin) else {
							return nil
						}
						control = point
					} else {
						control = current.mirroring(lastQuadControl)
					}
					guard let point = reader.point(from: origin) else { return nil }
					segments.append(.quadCurve(to: point, control: control))
					current = point
					quadControl = control
				case UInt8(ascii: "z"):
					segments.append(.close)
					current = start
				default:
					return nil
				}
				lastCubicControl = cubicControl
				lastQuadControl = quadControl
			} while command != UInt8(ascii: "z") && reader.hasNumber()
		}
		guard reader.isAtEnd, !segments.isEmpty else { return nil }
		self.segments = segments
	}
}

extension CGPoint {
	/// This point's reflection of a control point, or this point when there
	/// is none, as SVG's smooth curves work out their first control point.
	fileprivate func mirroring(_ control: CGPoint?) -> CGPoint {
		guard let control else { return self }
		return CGPoint(x: 2 * x - control.x, y: 2 * y - control.y)
	}
}

/// Reads path data's commands and numbers, skipping spaces and commas.
private struct Reader {
	private let bytes: [UInt8]
	private var index = 0

	init(_ text: String) {
		bytes = Array(text.utf8)
	}

	var isAtEnd: Bool {
		mutating get {
			skipSeparators()
			return index == bytes.count
		}
	}

	/// The next command letter, or `nil` at the end or before anything else.
	mutating func command() -> UInt8? {
		skipSeparators()
		guard let byte = peek(), (byte | 0x20) >= UInt8(ascii: "a"),
			(byte | 0x20) <= UInt8(ascii: "z")
		else { return nil }
		index += 1
		return byte
	}

	/// Whether a number comes next, which repeats the last command.
	mutating func hasNumber() -> Bool {
		skipSeparators()
		guard let byte = peek() else { return false }
		return byte.isDigit || byte == UInt8(ascii: "-")
			|| byte == UInt8(ascii: "+") || byte == UInt8(ascii: ".")
	}

	/// The next number.
	///
	/// Numbers can run together, as in `1.5.5` (1.5 and .5) or `1-2` (1 and
	/// -2), since a second point or sign can only start another.
	mutating func number() -> Double? {
		skipSeparators()
		let start = index
		if let byte = peek(),
			byte == UInt8(ascii: "-") || byte == UInt8(ascii: "+")
		{
			index += 1
		}
		var digits = skipDigits()
		if peek() == UInt8(ascii: ".") {
			index += 1
			digits += skipDigits()
		}
		guard digits > 0 else {
			index = start
			return nil
		}
		if let byte = peek(), byte | 0x20 == UInt8(ascii: "e") {
			let mantissaEnd = index
			index += 1
			if let sign = peek(),
				sign == UInt8(ascii: "-") || sign == UInt8(ascii: "+")
			{
				index += 1
			}
			if skipDigits() == 0 { index = mantissaEnd }
		}
		return Double(String(decoding: bytes[start..<index], as: UTF8.self))
	}

	/// The next two numbers as a point, offset by an origin.
	mutating func point(from origin: CGPoint) -> CGPoint? {
		guard let x = number(), let y = number() else { return nil }
		return CGPoint(x: origin.x + x, y: origin.y + y)
	}

	private func peek() -> UInt8? {
		index < bytes.count ? bytes[index] : nil
	}

	private mutating func skipDigits() -> Int {
		let start = index
		while let byte = peek(), byte.isDigit { index += 1 }
		return index - start
	}

	private mutating func skipSeparators() {
		while let byte = peek(),
			byte == UInt8(ascii: " ") || byte == UInt8(ascii: ",")
				|| byte == UInt8(ascii: "\n") || byte == UInt8(ascii: "\t")
				|| byte == UInt8(ascii: "\r")
		{
			index += 1
		}
	}
}

extension UInt8 {
	fileprivate var isDigit: Bool {
		self >= UInt8(ascii: "0") && self <= UInt8(ascii: "9")
	}
}
