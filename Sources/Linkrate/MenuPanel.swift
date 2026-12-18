import LinkrateCore
import SwiftUI

/// The panel that opens from the menu bar item: the current speeds, the
/// last minute as a graph, and the connection.
///
/// It takes the app window's look: dark glass cards, lime light behind the
/// speeds that brightens while traffic flows, ticks lit to each speed like
/// the speed test's dial, and lime for what's live. Motion only says
/// something: digits roll to their new value, and a direction's badge
/// lights up while traffic flows. Nothing animates on open, since the panel
/// opens many times a day, and nothing animates on its own.
struct MenuPanel: View {
	let monitor: TrafficMonitor
	let preferences: Preferences
	let placement: StatusItemPlacement
	/// Whether the panel is open, so its animations run only while it is.
	let visibility: PanelVisibility
	let openSettings: () -> Void
	let openSpeedTest: () -> Void

	var body: some View {
		content
			.environment(\.isOnScreen, visibility.isShown)
	}

	private var content: some View {
		VStack(alignment: .leading, spacing: 12) {
			PanelHeader(interface: monitor.primaryInterface)
				.padding(.horizontal, 2)
			HStack(spacing: 10) {
				ForEach(Direction.allCases, id: \.self) { direction in
					let speed = direction.speed(in: monitor.current)
					SpeedReading(
						direction: direction,
						quantity: rate(speed),
						fraction: SpeedGaugeScale.fraction(bytesPerSecond: speed),
						isActive: speed >= SpeedReading.activeThreshold
					)
				}
			}
			LastMinuteChart(
				history: monitor.history,
				unit: preferences.rateUnit
			)
			ConnectionRows(
				interface: monitor.primaryInterface,
				totals: monitor.totals
			)
			if placement.isHiddenByNotch {
				NotchNote()
			}
			footer
				.padding(.top, 2)
		}
		.padding(14)
		.frame(width: 340)
		.foregroundStyle(Palette.paper)
		.background {
			PanelLight(
				isBusy: Direction.allCases.contains {
					$0.speed(in: monitor.current) >= SpeedReading.activeThreshold
				}
			)
		}
	}

	private var footer: some View {
		VStack(spacing: 8) {
			SpeedTestButton(action: openSpeedTest)
			HStack {
				Button(action: openSettings) {
					Label("Settings…", icon: .settings01)
						.font(.typeface(size: 13, weight: 550))
				}
				Spacer()
				Button {
					NSApp.terminate(nil)
				} label: {
					Label("Quit Linkrate", icon: .power)
						.font(.typeface(size: 13, weight: 550))
				}
			}
		}
		.controlSize(.large)
		.panelButtonStyle()
	}

	private func rate(_ bytesPerSecond: Double) -> FormattedQuantity {
		QuantityFormatter.rate(
			bytesPerSecond: bytesPerSecond, unit: preferences.rateUnit
		)
	}
}

/// Download or upload, with the icon and colour each has in the panel.
enum Direction: CaseIterable {
	case download
	case upload

	var title: String {
		switch self {
		case .download: "download"
		case .upload: "upload"
		}
	}

	var arrow: String {
		switch self {
		case .download: "↓"
		case .upload: "↑"
		}
	}

	var icon: HugeIcon {
		switch self {
		case .download: .arrowDown02
		case .upload: .arrowUp02
		}
	}

	/// Download is the live figure people watch, so it takes the lime;
	/// upload is paper.
	var color: Color {
		switch self {
		case .download: Palette.lime
		case .upload: Palette.paper
		}
	}

	func speed(in sample: Throughput) -> Double {
		switch self {
		case .download: sample.download
		case .upload: sample.upload
		}
	}
}

/// Linkrate's mark and name, and whether the Mac is online and through
/// what.
private struct PanelHeader: View {
	let interface: PrimaryInterface?

	var body: some View {
		HStack(spacing: 10) {
			LanesMark()
				.frame(width: 32, height: 32)
				.surface(cornerRadius: 9)
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 3) {
				Text("Linkrate")
					.font(.typeface(size: 15, weight: 600))
				Text(status)
					.font(.label)
					.foregroundStyle(Palette.steel)
			}
			Spacer()
		}
	}

	private var status: String {
		guard let interface else { return "offline" }
		guard let displayName = interface.displayName else {
			return interface.name
		}
		return "\(displayName) · \(interface.name)"
	}
}

/// Linkrate's mark, as on its app icon: download and upload as two lanes
/// passing each other.
struct LanesMark: View {
	var body: some View {
		HStack(alignment: .top, spacing: 2) {
			Capsule().fill(Palette.lime)
				.frame(width: 6, height: 15)
			Capsule().fill(Palette.paper)
				.frame(width: 6, height: 15)
				.padding(.top, 4)
		}
	}
}

/// The current speed in one direction, set large on its own surface.
private struct SpeedReading: View {
	/// The speed above which a direction counts as busy, in bytes per
	/// second: below it is the background chatter every Mac has.
	static let activeThreshold: Double = 1_000

	let direction: Direction
	let quantity: FormattedQuantity
	/// The speed on the speed test dial's scale, from 0 to 1.
	let fraction: Double
	let isActive: Bool
	@Environment(\.isOnScreen) private var isOnScreen

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 7) {
				badge
				Text(direction.title)
					.font(.label)
					.foregroundStyle(Palette.steel)
			}
			HStack(alignment: .firstTextBaseline, spacing: 4) {
				Text(quantity.value)
					.font(.typeface(size: 30, weight: 700))
					.tracking(-0.6)
					.monospacedDigit()
					.foregroundStyle(direction.color)
					.rollingDigits()
				Text(quantity.unit)
					.font(.typeface(size: 12))
					.foregroundStyle(Palette.steel)
			}
			LevelTicks(
				fraction: fraction, color: direction.color, isActive: isActive
			)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(12)
		.glassCard(cornerRadius: 18)
		// Digits roll to each new reading rather than jump; the badge
		// lights up or dims as traffic starts and stops. Only while the
		// panel is open: a closed popover still gets each reading, and
		// would roll them where no one sees it.
		.animation(changes, value: quantity)
		.animation(changes, value: isActive)
		.accessibilityElement(children: .combine)
	}

	private var changes: Animation? {
		isOnScreen ? .easeOut(duration: 0.2) : nil
	}

	/// The direction's arrow in a circle, filled while traffic flows.
	private var badge: some View {
		Icon(direction.icon, size: 12, lineWidth: 2.5)
			.foregroundStyle(isActive ? Palette.ink : Palette.steel)
			.frame(width: 20, height: 20)
			.background {
				Circle().fill(isActive ? direction.color : .clear)
			}
			.overlay {
				Circle().strokeBorder(
					isActive ? .clear : Palette.rule, lineWidth: 1
				)
			}
	}
}

/// The connection's details as ruled rows, each with its icon: label on
/// the left, value on the right.
private struct ConnectionRows: View {
	let interface: PrimaryInterface?
	let totals: ByteTotals

	var body: some View {
		VStack(spacing: 0) {
			row("local ip", icon: .globe02) {
				Text(interface?.localAddress ?? "—")
					.textSelection(.enabled)
			}
			Hairline().padding(.leading, 38)
			row("since launch", icon: .history) {
				HStack(spacing: 10) {
					total(.download, totals.received)
					total(.upload, totals.sent)
				}
			}
		}
		.padding(.horizontal, 12)
		.glassCard(cornerRadius: 18)
	}

	private func row(
		_ label: String,
		icon: HugeIcon,
		@ViewBuilder value: () -> some View
	) -> some View {
		HStack(spacing: 10) {
			Icon(icon, size: 16)
				.foregroundStyle(Palette.steel)
			Text(label)
				.font(.label)
				.foregroundStyle(Palette.steel)
			Spacer()
			value()
				.font(.typeface(size: 13))
				.monospacedDigit()
				.lineLimit(1)
		}
		.padding(.vertical, 10)
		.accessibilityElement(children: .combine)
	}

	private func total(_ direction: Direction, _ bytes: UInt64) -> some View {
		let size = QuantityFormatter.size(bytes: bytes).description
		return HStack(spacing: 3) {
			Text(direction.arrow).foregroundStyle(Palette.steel)
			Text(size)
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(direction.title): \(size)")
	}
}

/// Explains why the menu bar item is cut off, and how to move it.
private struct NotchNote: View {
	var body: some View {
		HStack(alignment: .firstTextBaseline, spacing: 10) {
			Icon(.layoutAlignTop, size: 15)
			Text(
				"The camera housing covers part of Linkrate in the menu bar. "
					+ "Hold ⌘ and drag it to the right, or choose a narrower "
					+ "style in Settings."
			)
			.fixedSize(horizontal: false, vertical: true)
		}
		.font(.typeface(size: 12))
		.foregroundStyle(Palette.steel)
		.padding(12)
		.glassCard(cornerRadius: 18)
	}
}

extension EnvironmentValues {
	/// Whether the view's panel or window is on screen.
	///
	/// The panel's animations run only while it is. SwiftUI keeps animating
	/// views in a closed popover, and Linkrate runs all day.
	@Entry var isOnScreen = true
}

/// Lime light pooled behind the speeds, brighter while traffic flows and
/// faint when it's quiet, as the window's aura is.
private struct PanelLight: View {
	let isBusy: Bool
	@Environment(\.isOnScreen) private var isOnScreen

	var body: some View {
		ZStack {
			Palette.ink.opacity(0.45)
			RadialGradient(
				colors: [Palette.lime.opacity(0.26), Palette.lime.opacity(0)],
				center: UnitPoint(x: 0.3, y: 0.16),
				startRadius: 0,
				endRadius: 250
			)
			.opacity(isBusy ? 1 : 0.35)
		}
		.animation(isOnScreen ? .easeInOut(duration: 0.6) : nil, value: isBusy)
		.allowsHitTesting(false)
	}
}

/// A speed as a row of ticks lit up to it, on the same scale as the speed
/// test's dial.
private struct LevelTicks: View {
	let fraction: Double
	let color: Color
	let isActive: Bool
	private static let count = 26

	var body: some View {
		Canvas { context, size in
			let gap: CGFloat = 2.4
			let count = CGFloat(Self.count)
			let width = (size.width - gap * (count - 1)) / count
			let lit = Int((fraction * Double(Self.count)).rounded())
			for index in 0..<Self.count {
				let rect = CGRect(
					x: CGFloat(index) * (width + gap), y: 0,
					width: width, height: size.height
				)
				let path = Path(roundedRect: rect, cornerRadius: width / 2)
				if index < lit {
					// Brightest at the tip, as on the dial.
					let ramp = Double(index + 1) / Double(lit)
					context.fill(path, with: .color(color.opacity(0.4 + 0.6 * ramp)))
				} else {
					context.fill(path, with: .color(Palette.paper.opacity(0.13)))
				}
			}
		}
		.frame(height: 9)
		.shadow(color: isActive ? color.opacity(0.55) : .clear, radius: 4)
		.accessibilityHidden(true)
	}
}

/// The way to the speed test: a raised lime cap, like the dial's Start.
private struct SpeedTestButton: View {
	let action: () -> Void
	@State private var isHovered = false

	var body: some View {
		Button(action: action) {
			Label("Speed Test…", icon: .dashboardSpeed02)
				.font(.typeface(size: 13, weight: 650))
				.foregroundStyle(Palette.ink)
				.frame(maxWidth: .infinity)
				.frame(height: 34)
				.background {
					Capsule()
						.fill(Palette.lime)
						.overlay {
							Capsule().fill(
								LinearGradient(
									colors: [.white.opacity(0.3), .white.opacity(0)],
									startPoint: .top,
									endPoint: .center
								)
							)
						}
				}
				.overlay {
					Capsule().strokeBorder(
						LinearGradient(
							colors: [.white.opacity(0.6), .black.opacity(0.15)],
							startPoint: .top,
							endPoint: .bottom
						),
						lineWidth: 1
					)
				}
				.shadow(color: .black.opacity(0.35), radius: 4, y: 3)
				.shadow(
					color: Palette.lime.opacity(isHovered ? 0.4 : 0.18), radius: 14
				)
				.contentShape(Capsule())
		}
		.buttonStyle(PressStyle(scale: 0.98))
		.onHover { isHovered = $0 }
		.animation(.easeOut(duration: 0.15), value: isHovered)
	}
}
