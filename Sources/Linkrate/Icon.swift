import LinkrateCore
import OSLog
import SwiftUI

/// An icon from Hugeicons' free stroke set, stroked in the foreground style.
///
/// `size` is the icon's square, in points. `lineWidth` is the stroke on the
/// icon's own 24-point grid, so it grows with the icon: Hugeicons draws at
/// 1.5, and a small icon beside heavy text wants more.
struct Icon: View {
	private let icon: HugeIcon
	private let size: CGFloat
	private let lineWidth: CGFloat

	init(_ icon: HugeIcon, size: CGFloat, lineWidth: CGFloat = 1.5) {
		self.icon = icon
		self.size = size
		self.lineWidth = lineWidth
	}

	var body: some View {
		IconShape(icon: icon)
			.stroke(
				style: StrokeStyle(
					lineWidth: lineWidth * size / 24, lineCap: .round,
					lineJoin: .round
				)
			)
			.frame(width: size, height: size)
			// A shape has no baseline, so text would line up with its bottom
			// edge. This one sits its middle near the middle of capitals, as
			// a symbol does.
			.alignmentGuide(.firstTextBaseline) { $0.height * 0.8 }
			.alignmentGuide(.lastTextBaseline) { $0.height * 0.8 }
			.accessibilityHidden(true)
	}
}

extension Label where Title == Text, Icon == Linkrate.Icon {
	/// A button's label with a Hugeicons icon, sized for 13-point text.
	@MainActor
	init(_ title: LocalizedStringKey, icon: HugeIcon) {
		self.init {
			Text(title)
		} icon: {
			Linkrate.Icon(icon, size: 16)
		}
	}
}

/// The icons Linkrate draws, by their names in Hugeicons.
///
/// The outlines are copied from `@hugeicons/core-free-icons` 4.5.0 (MIT,
/// see `Hugeicons-LICENSE.txt`). They're drawn as shapes, not shipped as
/// images: they stay sharp at any size, take the view's colour, and need
/// nothing macOS 14 can't do. To add one, copy each element of its stroke
/// icon from the package or hugeicons.com, dropping repeats.
enum HugeIcon: CaseIterable {
	case arrowDown02
	case arrowUp02
	case arrowUpRight01
	case chartColumn
	case dashboardSpeed02
	case globe02
	case history
	case informationCircle
	case layoutAlignTop
	case power
	case pulse01
	case radioTower
	case refresh
	case settings01
	case stop

	/// The icon's strokes, on its 24-point grid.
	fileprivate var strokes: [Stroke] {
		switch self {
		case .arrowDown02:
			[
				.path("M12 18.502V5.00195"),
				.path(
					"M18 13.002C18 13.002 13.5811 19.0019 12 19.002C10.4188 19.002 6 13.002 6 13.002"
				),
			]
		case .arrowUp02:
			[
				.path("M12 5.5V19"),
				.path(
					"M18 11C18 11 13.5811 5.00001 12 5C10.4188 4.99999 6 11 6 11"
				),
			]
		case .chartColumn:
			[
				.path("M8 9V17"),
				.path("M13 5V17"),
				.path("M18 13V17"),
				.path(
					"M3 3V13C3 16.7712 3 18.6569 4.17157 19.8284C5.34315 21 7.22876 21 11 21H21"
				),
			]
		case .dashboardSpeed02:
			[
				.circle(x: 12, y: 18, radius: 3),
				.path("M12 15V10"),
				.path(
					"M22 13C22 7.47715 17.5228 3 12 3C6.47715 3 2 7.47715 2 13"
				),
			]
		case .arrowUpRight01:
			[
				.path(
					"M9 6.65032C9 6.65032 15.9383 6.10759 16.9154 7.08463C17.8924 8.06167 17.3496 15 17.3496 15M16.5 7.5L6.5 17.5"
				)
			]
		case .globe02:
			[
				.circle(x: 12, y: 12, radius: 10),
				.path(
					"M8 12C8 18 12 22 12 22C12 22 16 18 16 12C16 6 12 2 12 2C12 2 8 6 8 12Z"
				),
				.path("M21 15H3"),
				.path("M21 9H3"),
			]
		case .history:
			[
				.path(
					"M3.49902 14.9656C4.72475 18.4791 8.06749 21 11.999 21C16.9696 21 20.999 16.9706 20.999 12C20.999 7.02944 16.9696 3 11.999 3C8.29827 3 4.8984 5.6756 3.68943 8.5"
				),
				.path("M11.999 7V12L14.999 14"),
				.path(
					"M7.49751 8.74363C7.49751 8.74363 3.81388 9.3026 3.25487 8.7436C2.69585 8.1846 3.25488 4.50098 3.25488 4.50098"
				),
			]
		case .informationCircle:
			[
				.circle(x: 12, y: 12, radius: 10),
				.path("M12 16V12"),
				.path(
					"M12.125 8.25H12M12.25 8.25C12.25 8.11193 12.1381 8 12 8C11.8619 8 11.75 8.11193 11.75 8.25C11.75 8.38807 11.8619 8.5 12 8.5C12.1381 8.5 12.25 8.38807 12.25 8.25Z"
				),
			]
		case .layoutAlignTop:
			[
				.path(
					"M11 3H13C16.7712 3 18.6569 3 19.8284 4.17157C21 5.34315 21 7.22876 21 11V13C21 16.7712 21 18.6569 19.8284 19.8284C18.6569 21 16.7712 21 13 21H11C7.22876 21 5.34315 21 4.17157 19.8284C3 18.6569 3 16.7712 3 13V11C3 7.22876 3 5.34315 4.17157 4.17157C5.34315 3 7.22876 3 11 3Z"
				),
				.path("M16 8H8"),
			]
		case .power:
			[
				.path(
					"M18.7083 6C20.1334 7.59227 21 9.69494 21 12C21 16.9706 16.9706 21 12 21C7.02944 21 3 16.9706 3 12C3 9.69494 3.86656 7.59227 5.29168 6"
				),
				.path("M12 3V12"),
			]
		case .pulse01:
			[.path("M2 12H6L7.5 8L9.5 15L13 6L15.5 18L18 12H22")]
		case .radioTower:
			[
				.circle(x: 11.9922, y: 8.65723, radius: 2),
				.path(
					"M15.5277 12.1931C17.4803 10.2405 17.4803 7.07469 15.5277 5.12207M8.45665 12.1931C6.50403 10.2405 6.50403 7.07469 8.45665 5.12207"
				),
				.path(
					"M17.649 14.3137C20.7732 11.1895 20.7732 6.12419 17.649 3M6.33533 14.3137C3.21114 11.1895 3.21114 6.12419 6.33533 3"
				),
				.path("M11.9922 11V21M8.49219 21H15.4922"),
			]
		case .refresh:
			[
				.path(
					"M20.0092 2V5.13219C20.0092 5.42605 19.6418 5.55908 19.4537 5.33333C17.6226 3.2875 14.9617 2 12 2C6.47715 2 2 6.47715 2 12C2 17.5228 6.47715 22 12 22C17.5228 22 22 17.5228 22 12"
				)
			]
		case .settings01:
			[
				.path(
					"M3.95631 10.5829L3.03254 9.07084C2.74505 8.60024 2.7389 8.00978 3.01652 7.5333L3.63533 6.47124C3.90953 6.00064 4.41721 5.71571 4.96162 5.7269L6.69131 5.76245C6.92616 5.76728 7.15379 5.68727 7.34333 5.54846C7.79531 5.21745 8.28334 4.93276 8.80042 4.70139C9.01191 4.60675 9.19222 4.45165 9.30469 4.24903L10.1203 2.77965C10.3847 2.30328 10.8865 2.00781 11.4312 2.00781H12.6937C13.2384 2.00781 13.7403 2.30329 14.0047 2.77966L14.8202 4.24902C14.9327 4.45165 15.113 4.60675 15.3245 4.70139C15.8416 4.93274 16.3296 5.2174 16.7815 5.54838C16.9711 5.68718 17.1987 5.76718 17.4336 5.76235L19.1634 5.72676C19.7078 5.71557 20.2155 6.00049 20.4897 6.47111L21.1085 7.53314C21.3862 8.00963 21.38 8.60009 21.0925 9.07068L20.1687 10.5828C20.0481 10.7803 20.002 11.0134 20.0235 11.2439C20.0707 11.7486 20.0707 12.267 20.0235 12.7717C20.002 13.0022 20.0481 13.2353 20.1687 13.4329L21.0924 14.9448C21.3799 15.4154 21.3861 16.0058 21.1084 16.4823L20.4896 17.5444C20.2154 18.015 19.7077 18.2999 19.1633 18.2887L17.4338 18.2531C17.1989 18.2483 16.9713 18.3283 16.7817 18.4671C16.3297 18.7982 15.8416 19.0829 15.3245 19.3142C15.113 19.4089 14.9327 19.564 14.8202 19.7666L14.0047 21.236C13.7403 21.7123 13.2384 22.0078 12.6937 22.0078H11.4312C10.8866 22.0078 10.3847 21.7123 10.1203 21.236L9.30468 19.7665C9.19222 19.5639 9.01191 19.4088 8.80042 19.3142C8.28329 19.0828 7.79519 18.798 7.34316 18.467C7.15362 18.3282 6.92597 18.2482 6.69111 18.253L4.96175 18.2886C4.41733 18.2998 3.90963 18.0148 3.63543 17.5442L3.01663 16.4822C2.739 16.0057 2.74515 15.4152 3.03264 14.9446L3.95631 13.4327C4.07699 13.2351 4.12309 13.002 4.10154 12.7715C4.05437 12.267 4.05438 11.7486 4.10154 11.244C4.12308 11.0135 4.07699 10.7805 3.95631 10.5829Z"
				),
				.circle(x: 12.0625, y: 12.0078, radius: 3.5),
			]
		case .stop:
			[
				.path(
					"M4 12C4 8.72077 4 7.08116 4.81382 5.91891C5.1149 5.48891 5.48891 5.1149 5.91891 4.81382C7.08116 4 8.72077 4 12 4C15.2792 4 16.9188 4 18.0811 4.81382C18.5111 5.1149 18.8851 5.48891 19.1862 5.91891C20 7.08116 20 8.72077 20 12C20 15.2792 20 16.9188 19.1862 18.0811C18.8851 18.5111 18.5111 18.8851 18.0811 19.1862C16.9188 20 15.2792 20 12 20C8.72077 20 7.08116 20 5.91891 19.1862C5.48891 18.8851 5.1149 18.5111 4.81382 18.0811C4 16.9188 4 15.2792 4 12Z"
				)
			]
		}
	}
}

/// One element of an icon: an SVG path or a circle.
private enum Stroke {
	case path(String)
	case circle(x: CGFloat, y: CGFloat, radius: CGFloat)
}

extension HugeIcon {
	/// The icon's outline on its 24-point grid, read once.
	fileprivate var outline: Path { Self.outlines[self] ?? Path() }

	private static let outlines = Dictionary(
		uniqueKeysWithValues: allCases.map { ($0, $0.makeOutline()) }
	)

	private func makeOutline() -> Path {
		var outline = Path()
		for stroke in strokes {
			switch stroke {
			case .circle(let x, let y, let radius):
				outline.addEllipse(
					in: CGRect(
						x: x - radius, y: y - radius, width: 2 * radius,
						height: 2 * radius
					)
				)
			case .path(let data):
				guard let path = SVGPath(data) else {
					Logger(subsystem: "dev.monarcode.linkrate", category: "icon")
						.error(
							"Can't read an outline of \(String(describing: self), privacy: .public)"
						)
					continue
				}
				for segment in path.segments {
					switch segment {
					case .move(let point):
						outline.move(to: point)
					case .line(let point):
						outline.addLine(to: point)
					case .quadCurve(let point, let control):
						outline.addQuadCurve(to: point, control: control)
					case .curve(let point, let control1, let control2):
						outline.addCurve(
							to: point, control1: control1, control2: control2
						)
					case .close:
						outline.closeSubpath()
					}
				}
			}
		}
		return outline
	}
}

/// An icon's outline, scaled from its grid to fill the middle of a frame.
private struct IconShape: Shape {
	let icon: HugeIcon

	func path(in rect: CGRect) -> Path {
		let scale = min(rect.width, rect.height) / 24
		return icon.outline.applying(
			CGAffineTransform(
				translationX: rect.midX - 12 * scale, y: rect.midY - 12 * scale
			)
			.scaledBy(x: scale, y: scale)
		)
	}
}
