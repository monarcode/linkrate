import LinkrateCore
import SwiftUI

/// The panel that opens from the menu bar item: the current speeds, the
/// last minute as a graph, and the connection.
///
/// It takes the effetch family's palette: dark, steel for everything
/// secondary, and lime only for what's live. Motion only says something:
/// the online dot pulses, digits roll to their new value, and a direction's
/// badge lights up while traffic flows. Nothing animates on open, since the
/// panel opens many times a day.
struct MenuPanel: View {
	let monitor: TrafficMonitor
	let preferences: Preferences
	let placement: StatusItemPlacement
	let openSettings: () -> Void

	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			PanelHeader(interface: monitor.primaryInterface)
				.padding(.horizontal, 2)
			HStack(spacing: 10) {
				ForEach(Direction.allCases, id: \.self) { direction in
					let speed = direction.speed(in: monitor.current)
					SpeedReading(
						direction: direction,
						quantity: rate(speed),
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
	}

	private var footer: some View {
		HStack {
			Button(action: openSettings) {
				Label("Settings…", systemImage: "gearshape")
					.font(.geist(size: 13, weight: 550))
			}
			Spacer()
			Button {
				NSApp.terminate(nil)
			} label: {
				Label("Quit Linkrate", systemImage: "power")
					.font(.geist(size: 13, weight: 550))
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

/// Download or upload, with the symbol and colour each has in the panel.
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

	var symbol: String {
		switch self {
		case .download: "arrow.down"
		case .upload: "arrow.up"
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
					.font(.geist(size: 15, weight: 600))
				HStack(spacing: 7) {
					LiveDot(isLive: interface != nil)
					Text(status)
						.font(.label)
						.foregroundStyle(Palette.steel)
				}
				.accessibilityElement(children: .combine)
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
private struct LanesMark: View {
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

/// A lime dot that sends out a slow ring while the Mac is online, and an
/// empty steel one when it's offline.
private struct LiveDot: View {
	let isLive: Bool
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		ZStack {
			if isLive && !reduceMotion {
				Circle()
					.stroke(Palette.lime, lineWidth: 1)
					.phaseAnimator([0.0, 1.0]) { ring, phase in
						ring
							.scaleEffect(1 + 1.8 * phase)
							.opacity(0.7 * (1 - phase))
					} animation: { phase in
						// Out over 1.6 seconds, then back to the dot at once.
						phase == 1 ? .easeOut(duration: 1.6) : nil
					}
			}
			Circle()
				.fill(isLive ? Palette.lime : .clear)
				.strokeBorder(isLive ? .clear : Palette.steel, lineWidth: 1)
		}
		.frame(width: 7, height: 7)
		.accessibilityHidden(true)
	}
}

/// The current speed in one direction, set large on its own surface.
private struct SpeedReading: View {
	/// The speed above which a direction counts as busy, in bytes per
	/// second: below it is the background chatter every Mac has.
	static let activeThreshold: Double = 1_000

	let direction: Direction
	let quantity: FormattedQuantity
	let isActive: Bool
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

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
					.font(.geist(size: 30, weight: 700))
					.tracking(-0.6)
					.monospacedDigit()
					.foregroundStyle(direction.color)
					.contentTransition(
						reduceMotion ? .opacity : .numericText()
					)
				Text(quantity.unit)
					.font(.geist(size: 12))
					.foregroundStyle(Palette.steel)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(12)
		.surface()
		// Digits roll to each new reading rather than jump; the badge
		// lights up or dims as traffic starts and stops.
		.animation(.easeOut(duration: 0.2), value: quantity)
		.animation(.easeOut(duration: 0.2), value: isActive)
		.accessibilityElement(children: .combine)
	}

	/// The direction's arrow in a circle, filled while traffic flows.
	private var badge: some View {
		Image(systemName: direction.symbol)
			.font(.system(size: 10, weight: .heavy))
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

/// The connection's details as ruled rows, each with its symbol: label on
/// the left, value on the right.
private struct ConnectionRows: View {
	let interface: PrimaryInterface?
	let totals: ByteTotals

	var body: some View {
		VStack(spacing: 0) {
			row("interface", symbol: interfaceSymbol) {
				Text(interfaceName)
			}
			Hairline().padding(.leading, 38)
			row("local ip", symbol: "network") {
				Text(interface?.localAddress ?? "—")
					.textSelection(.enabled)
			}
			Hairline().padding(.leading, 38)
			row("since launch", symbol: "clock.arrow.circlepath") {
				HStack(spacing: 10) {
					total(.download, totals.received)
					total(.upload, totals.sent)
				}
			}
		}
		.padding(.horizontal, 12)
		.surface()
	}

	private var interfaceSymbol: String {
		guard let interface else { return "wifi.slash" }
		return interface.displayName == "Wi-Fi" ? "wifi" : "cable.connector"
	}

	private var interfaceName: String {
		guard let interface else { return "none" }
		guard let displayName = interface.displayName else {
			return interface.name
		}
		return "\(displayName) (\(interface.name))"
	}

	private func row(
		_ label: String,
		symbol: String,
		@ViewBuilder value: () -> some View
	) -> some View {
		HStack(spacing: 10) {
			Image(systemName: symbol)
				.font(.system(size: 12, weight: .medium))
				.foregroundStyle(Palette.steel)
				.frame(width: 16)
			Text(label)
				.font(.label)
				.foregroundStyle(Palette.steel)
			Spacer()
			value()
				.font(.geist(size: 13))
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
			Image(systemName: "rectangle.topthird.inset.filled")
			Text(
				"The camera housing covers part of Linkrate in the menu bar. "
					+ "Hold ⌘ and drag it to the right, or choose a narrower "
					+ "style in Settings."
			)
			.fixedSize(horizontal: false, vertical: true)
		}
		.font(.geist(size: 12))
		.foregroundStyle(Palette.steel)
		.padding(12)
		.surface()
	}
}
