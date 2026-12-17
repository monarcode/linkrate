import Charts
import LinkrateCore
import SwiftUI

/// The panel that opens from the menu bar item: the current speeds, the
/// last minute as a graph, and the connection.
struct MenuPanel: View {
	let monitor: TrafficMonitor
	let preferences: Preferences
	let placement: StatusItemPlacement
	let openSettings: () -> Void

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			header
			GlassGroup(spacing: 10) {
				HStack(spacing: 10) {
					SpeedTile(
						title: "Download",
						symbol: "arrow.down",
						tint: .blue,
						quantity: rate(monitor.current.download)
					)
					SpeedTile(
						title: "Upload",
						symbol: "arrow.up",
						tint: .orange,
						quantity: rate(monitor.current.upload)
					)
				}
			}
			ThroughputChart(
				history: monitor.history,
				unit: preferences.rateUnit
			)
			.frame(height: 90)
			details
			if placement.isHiddenByNotch {
				NotchHint()
			}
			Divider()
			footer
		}
		.padding(16)
		.frame(width: 320)
	}

	private var header: some View {
		HStack(alignment: .firstTextBaseline) {
			Text("Linkrate").font(.headline)
			Spacer()
			if let interface = monitor.primaryInterface {
				Text(interface.displayName ?? interface.name)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			} else {
				Label("Offline", systemImage: "wifi.slash")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
		}
	}

	private var details: some View {
		Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
			if let interface = monitor.primaryInterface {
				DetailRow(
					label: "Interface",
					value: interface.displayName.map {
						"\($0) (\(interface.name))"
					} ?? interface.name
				)
				if let address = interface.localAddress {
					DetailRow(label: "Local IP", value: address)
				}
			}
			DetailRow(
				label: "Since launch",
				value: "↓ \(size(monitor.totals.received))"
					+ "   ↑ \(size(monitor.totals.sent))"
			)
		}
		.font(.callout)
	}

	private var footer: some View {
		HStack {
			Button("Settings…", action: openSettings)
			Spacer()
			Button("Quit Linkrate") { NSApp.terminate(nil) }
		}
		.panelButtonStyle()
	}

	private func rate(_ bytesPerSecond: Double) -> FormattedQuantity {
		QuantityFormatter.rate(
			bytesPerSecond: bytesPerSecond, unit: preferences.rateUnit
		)
	}

	private func size(_ bytes: UInt64) -> String {
		QuantityFormatter.size(bytes: bytes).description
	}
}

/// Explains why the menu bar item is cut off, and how to move it.
private struct NotchHint: View {
	var body: some View {
		Label {
			Text(
				"The camera housing covers part of Linkrate in the menu bar. "
					+ "Hold ⌘ and drag it to the right, or choose a narrower "
					+ "style in Settings."
			)
		} icon: {
			Image(systemName: "rectangle.topthird.inset.filled")
		}
		.font(.callout)
		.foregroundStyle(.secondary)
		.fixedSize(horizontal: false, vertical: true)
		.padding(10)
		.cardBackground(tint: .yellow)
	}
}

private struct SpeedTile: View {
	let title: String
	let symbol: String
	let tint: Color
	let quantity: FormattedQuantity

	var body: some View {
		VStack(alignment: .leading, spacing: 2) {
			Label(title, systemImage: symbol)
				.font(.caption)
				.foregroundStyle(tint)
			HStack(alignment: .firstTextBaseline, spacing: 3) {
				Text(quantity.value)
					.font(.system(.title, design: .rounded, weight: .semibold))
					.monospacedDigit()
					.contentTransition(.numericText())
				Text(quantity.unit)
					.font(.callout)
					.foregroundStyle(.secondary)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(10)
		.cardBackground(tint: tint)
		.accessibilityElement(children: .combine)
	}
}

private struct DetailRow: View {
	let label: String
	let value: String

	var body: some View {
		GridRow {
			Text(label).foregroundStyle(.secondary)
			Text(value).monospacedDigit().textSelection(.enabled)
		}
	}
}

/// The last minute of download and upload speeds.
private struct ThroughputChart: View {
	let history: ThroughputHistory
	let unit: RateUnit

	private struct Point: Identifiable {
		let id: Int
		let series: String
		let index: Int
		let value: Double
	}

	private var points: [Point] {
		let offset = history.capacity - history.samples.count
		return history.samples.enumerated().flatMap { index, sample in
			[
				Point(
					id: index * 2, series: "Download",
					index: index + offset, value: sample.download
				),
				Point(
					id: index * 2 + 1, series: "Upload",
					index: index + offset, value: sample.upload
				),
			]
		}
	}

	var body: some View {
		Chart(points) { point in
			LineMark(
				x: .value("Time", point.index),
				y: .value("Speed", point.value),
				series: .value("Direction", point.series)
			)
			.foregroundStyle(by: .value("Direction", point.series))
			.interpolationMethod(.monotone)
			.lineStyle(StrokeStyle(lineWidth: 1.5))
		}
		.chartForegroundStyleScale([
			"Download": Color.blue, "Upload": Color.orange,
		])
		.chartLegend(.hidden)
		.chartXScale(domain: 0...(history.capacity - 1))
		.chartXAxis(.hidden)
		.chartYScale(domain: 0...max(history.peak * 1.15, 1))
		.chartYAxis {
			AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) {
				value in
				AxisGridLine()
				AxisValueLabel {
					if let bytes = value.as(Double.self) {
						Text(
							QuantityFormatter.rate(
								bytesPerSecond: bytes, unit: unit
							).description
						)
						.font(.caption2)
					}
				}
			}
		}
		.accessibilityLabel("Speeds over the last minute")
	}
}
