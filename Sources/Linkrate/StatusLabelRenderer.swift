import AppKit
import LinkrateCore

/// Draws the menu bar item: the icon and the speeds, as one template image
/// so the menu bar tints it for light and dark menu bars.
///
/// Every column has a fixed width, measured from the widest number and
/// unit, so the item never changes width and the menu bar never shifts.
enum StatusLabelRenderer {
	/// What to draw.
	struct Content {
		var download: FormattedQuantity
		var upload: FormattedQuantity
		var unit: RateUnit
		var style: LabelStyle
		var showsIcon: Bool
	}

	private static let iconGap: CGFloat = 4
	/// The widest a number gets.
	///
	/// `QuantityFormatter` never gives more than four characters, and digits
	/// are monospaced, so any four do.
	private static let widestValue = "88.8"

	static func image(for content: Content, height: CGFloat) -> NSImage {
		let showsIcon = content.showsIcon || content.style == .iconOnly

		let lines: [Line]
		let font: NSFont
		switch content.style {
		case .stacked:
			font = .monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold)
			lines = [
				Line(cells: [Cell(arrow: "↑", quantity: content.upload)]),
				Line(cells: [Cell(arrow: "↓", quantity: content.download)]),
			]
		case .inline:
			font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
			lines = [
				Line(cells: [
					Cell(arrow: "↓", quantity: content.download),
					Cell(arrow: "↑", quantity: content.upload),
				])
			]
		case .iconOnly:
			font = .systemFont(ofSize: 12)
			lines = []
		}

		let columns = Columns(
			font: font,
			units: QuantityFormatter.rateSymbols(for: content.unit)
		)
		let textWidth = lines.map { columns.width(of: $0) }.max() ?? 0
		let iconWidth = showsIcon ? Lanes.size.width : 0
		let gap = showsIcon && textWidth > 0 ? iconGap : 0
		let size = NSSize(
			width: ceil(iconWidth + gap + textWidth),
			height: height
		)

		return drawImage(size: size) {
			if showsIcon {
				Lanes.draw(
					at: NSPoint(x: 0, y: (height - Lanes.size.height) / 2)
				)
			}
			let lineHeight = ceil(font.ascender - font.descender)
			let blockHeight = lineHeight * CGFloat(lines.count)
			var y = (height + blockHeight) / 2 - lineHeight
			for line in lines {
				columns.draw(line, at: NSPoint(x: iconWidth + gap, y: y))
				y -= lineHeight
			}
		}
	}

	/// Draws into a bitmap at the screen's scale, and wraps it in a template
	/// image of `size` points.
	private static func drawImage(
		size: NSSize,
		draw: () -> Void
	) -> NSImage {
		let scale = NSScreen.main?.backingScaleFactor ?? 2
		let image = NSImage(size: size)
		image.isTemplate = true
		guard
			let bitmap = NSBitmapImageRep(
				bitmapDataPlanes: nil,
				pixelsWide: max(Int(size.width * scale), 1),
				pixelsHigh: max(Int(size.height * scale), 1),
				bitsPerSample: 8,
				samplesPerPixel: 4,
				hasAlpha: true,
				isPlanar: false,
				colorSpaceName: .deviceRGB,
				bytesPerRow: 0,
				bitsPerPixel: 0
			)
		else { return image }
		// The context takes its scale from the size, so set it first.
		bitmap.size = size
		guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
			return image
		}
		NSGraphicsContext.saveGraphicsState()
		NSGraphicsContext.current = context
		draw()
		NSGraphicsContext.restoreGraphicsState()
		image.addRepresentation(bitmap)
		return image
	}

	/// Linkrate's mark, as on the app icon: download and upload as two lanes
	/// passing each other.
	///
	/// Drawn rather than taken from an SF Symbol so the menu bar matches the
	/// icon. The sizes are halves of a point, so on a Retina screen every
	/// edge falls on a pixel.
	private enum Lanes {
		static let laneWidth: CGFloat = 4.5
		static let laneHeight: CGFloat = 12
		static let gap: CGFloat = 1.5
		/// How much lower the upload lane sits.
		static let drop: CGFloat = 3
		static let size = NSSize(
			width: laneWidth * 2 + gap, height: laneHeight + drop
		)

		static func draw(at origin: NSPoint) {
			NSColor.black.setFill()
			let radius = laneWidth / 2
			// The download lane, on the left, sits higher. Drawing is flipped
			// from the panel: y grows upward here.
			let download = NSRect(
				x: origin.x, y: origin.y + drop,
				width: laneWidth, height: laneHeight
			)
			let upload = NSRect(
				x: origin.x + laneWidth + gap, y: origin.y,
				width: laneWidth, height: laneHeight
			)
			for lane in [download, upload] {
				NSBezierPath(
					roundedRect: lane, xRadius: radius, yRadius: radius
				).fill()
			}
		}
	}

	private struct Cell {
		var arrow: String
		var quantity: FormattedQuantity
	}

	private struct Line {
		var cells: [Cell]
	}

	/// The column widths for one font: arrow, number (right-aligned), unit.
	private struct Columns {
		let attributes: [NSAttributedString.Key: Any]
		let arrowWidth: CGFloat
		let valueWidth: CGFloat
		let unitWidth: CGFloat
		let space: CGFloat
		let cellGap: CGFloat

		init(font: NSFont, units: [String]) {
			let attributes: [NSAttributedString.Key: Any] = [
				.font: font, .foregroundColor: NSColor.black,
			]
			self.attributes = attributes
			let width = { (text: String) in
				ceil((text as NSString).size(withAttributes: attributes).width)
			}
			arrowWidth = max(width("↑"), width("↓"))
			valueWidth = width(widestValue)
			unitWidth = units.map(width).max() ?? 0
			space = width(" ")
			cellGap = space * 2
		}

		var cellWidth: CGFloat {
			arrowWidth + space + valueWidth + space + unitWidth
		}

		func width(of line: Line) -> CGFloat {
			guard !line.cells.isEmpty else { return 0 }
			let count = CGFloat(line.cells.count)
			return cellWidth * count + cellGap * (count - 1)
		}

		func draw(_ line: Line, at origin: NSPoint) {
			var x = origin.x
			for cell in line.cells {
				(cell.arrow as NSString).draw(
					at: NSPoint(x: x, y: origin.y), withAttributes: attributes
				)
				let value = cell.quantity.value as NSString
				let valueWidth = value.size(withAttributes: attributes).width
				let valueX = x + arrowWidth + space + self.valueWidth
				value.draw(
					at: NSPoint(x: valueX - valueWidth, y: origin.y),
					withAttributes: attributes
				)
				(cell.quantity.unit as NSString).draw(
					at: NSPoint(x: valueX + space, y: origin.y),
					withAttributes: attributes
				)
				x += cellWidth + cellGap
			}
		}
	}
}
