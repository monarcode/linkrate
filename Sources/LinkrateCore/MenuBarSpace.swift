import CoreGraphics

/// The parts of the menu bar the camera housing leaves visible, on Macs
/// with a notch.
///
/// macOS adds menu bar items at the left end of the status area. When the
/// menu bar is full, that's under the notch, where an item is partly or
/// wholly hidden, and macOS doesn't move it.
public struct MenuBarSpace: Sendable, Equatable {
	/// The visible strip left of the notch, or empty without a notch.
	public var leftArea: CGRect
	/// The visible strip right of the notch, or empty without a notch.
	public var rightArea: CGRect

	/// Makes the space from the screen's two visible strips.
	///
	/// Pass `NSScreen`'s `auxiliaryTopLeftArea` and `auxiliaryTopRightArea`,
	/// in the screen's own coordinates.
	public init(leftArea: CGRect, rightArea: CGRect) {
		self.leftArea = leftArea
		self.rightArea = rightArea
	}

	/// Whether the screen has a notch.
	public var hasNotch: Bool {
		!leftArea.isEmpty || !rightArea.isEmpty
	}

	/// Whether the notch hides any of an item at `frame`, in the screen's
	/// own coordinates.
	///
	/// Only the horizontal position counts: the visible strips are as tall
	/// as the menu bar, and an item sits inside it.
	public func hides(_ frame: CGRect) -> Bool {
		guard hasNotch else { return false }
		return !fits(frame, in: leftArea) && !fits(frame, in: rightArea)
	}

	private func fits(_ frame: CGRect, in area: CGRect) -> Bool {
		// AppKit rounds window frames, so allow a point either side.
		!area.isEmpty && frame.minX >= area.minX - 1
			&& frame.maxX <= area.maxX + 1
	}
}
