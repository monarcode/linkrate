import LinkrateCore
import SwiftUI

/// The page title and the line under it, as every page of the app window
/// starts.
private struct PageHeader: View {
	let title: String
	let subtitle: String

	var body: some View {
		VStack(alignment: .leading, spacing: 5) {
			Text(title)
				.font(.typeface(size: 26, weight: 700))
				.tracking(-0.5)
			Text(subtitle)
				.font(.typeface(size: 13))
				.foregroundStyle(Palette.steel)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

/// The results of this session's speed tests, newest first.
struct HistoryPage: View {
	let model: SpeedTestModel
	let unit: RateUnit

	private var results: [SpeedTestResult] { model.results }
	let runTest: () -> Void

	var body: some View {
		VStack(alignment: .leading, spacing: 22) {
			PageHeader(
				title: "History",
				subtitle: "Tests you've run since Linkrate opened."
			)
			if results.isEmpty {
				empty
			} else {
				list
			}
		}
		.padding(.top, 44)
		.padding(.leading, 34)
		.padding(.trailing, 30)
		.padding(.bottom, 26)
		.frame(maxHeight: .infinity, alignment: .top)
	}

	private var empty: some View {
		VStack(spacing: 16) {
			Icon(.history, size: 32)
				.foregroundStyle(Palette.steel)
				.frame(width: 72, height: 72)
				.glassCard(cornerRadius: 36)
			VStack(spacing: 5) {
				Text("No tests yet")
					.font(.typeface(size: 17, weight: 600))
				Text("Run a speed test and its result shows up here.")
					.font(.typeface(size: 13))
					.foregroundStyle(Palette.steel)
			}
			Button(action: runTest) {
				Label("Go to Speed Test", icon: .dashboardSpeed02)
					.font(.typeface(size: 13, weight: 550))
			}
			.panelButtonStyle()
			.controlSize(.large)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.padding(.bottom, 40)
	}

	private var list: some View {
		VStack(spacing: 0) {
			HStack(spacing: 0) {
				column("tested", width: 150, alignment: .leading)
				column("download", alignment: .trailing)
				column("upload", alignment: .trailing)
				column("latency", alignment: .trailing)
				column("data used", alignment: .trailing)
			}
			.font(.label)
			.foregroundStyle(Palette.steel)
			.padding(.horizontal, 18)
			.padding(.vertical, 12)
			Hairline()
			ScrollView {
				// A session holds a handful of results: a plain stack, laid
				// out all at once, is enough.
				VStack(spacing: 0) {
					// Keyed by when each test ran, so a new result slides in at
					// the top rather than taking over the old top row.
					ForEach(results, id: \.date) { result in
						if result.date != results.first?.date {
							Hairline().padding(.horizontal, 18)
						}
						ResultRow(result: result, unit: unit)
							.transition(.opacity.combined(with: .offset(y: -8)))
					}
				}
			}
			.scrollIndicators(.never)
		}
		.glassCard()
	}

	private func column(
		_ title: String,
		width: CGFloat? = nil,
		alignment: Alignment
	) -> some View {
		Text(title)
			.frame(width: width, alignment: alignment)
			.frame(maxWidth: width == nil ? .infinity : nil, alignment: alignment)
	}
}

/// One past test: when, both speeds, latency and data used.
private struct ResultRow: View {
	let result: SpeedTestResult
	let unit: RateUnit

	var body: some View {
		HStack(spacing: 0) {
			VStack(alignment: .leading, spacing: 3) {
				Text(result.date.formatted(date: .omitted, time: .shortened))
					.font(.typeface(size: 14, weight: 600))
				Text(result.interface.map { "via \($0)" } ?? "")
					.font(.label)
					.foregroundStyle(Palette.steel)
			}
			.frame(width: 150, alignment: .leading)
			speed(result.downloadBytesPerSecond, color: Palette.lime)
			speed(result.uploadBytesPerSecond, color: Palette.paper)
			cell(QuantityFormatter.latency(result.idleLatency).description)
			cell(QuantityFormatter.size(bytes: result.bytesUsed).description)
		}
		.padding(.horizontal, 18)
		.padding(.vertical, 14)
		.accessibilityElement(children: .combine)
	}

	private func speed(_ bytesPerSecond: Double?, color: Color) -> some View {
		HStack(alignment: .firstTextBaseline, spacing: 3) {
			if let bytesPerSecond {
				let quantity = QuantityFormatter.rate(
					bytesPerSecond: bytesPerSecond, unit: unit
				)
				Text(quantity.value)
					.font(.typeface(size: 17, weight: 650))
					.foregroundStyle(color)
				Text(quantity.unit)
					.font(.typeface(size: 11))
					.foregroundStyle(Palette.steel)
			} else {
				Text("--").foregroundStyle(Palette.steel)
			}
		}
		.monospacedDigit()
		.frame(maxWidth: .infinity, alignment: .trailing)
	}

	private func cell(_ text: String) -> some View {
		Text(text)
			.font(.typeface(size: 14))
			.monospacedDigit()
			.frame(maxWidth: .infinity, alignment: .trailing)
	}
}

/// The data Linkrate has counted since it opened, and the speeds right
/// now.
struct UsagePage: View {
	let monitor: TrafficMonitor
	let unit: RateUnit

	var body: some View {
		VStack(alignment: .leading, spacing: 22) {
			PageHeader(title: "Usage", subtitle: subtitle)
			HStack(spacing: 12) {
				TotalCard(
					direction: .download,
					title: "downloaded",
					bytes: monitor.totals.received,
					speed: monitor.current.download,
					unit: unit
				)
				TotalCard(
					direction: .upload,
					title: "uploaded",
					bytes: monitor.totals.sent,
					speed: monitor.current.upload,
					unit: unit
				)
			}
			VStack(alignment: .leading, spacing: 12) {
				HStack(spacing: 7) {
					Icon(.pulse01, size: 13)
					Text("last minute")
					Spacer()
					ForEach(Direction.allCases, id: \.self) { direction in
						HStack(spacing: 5) {
							Capsule()
								.fill(direction.color)
								.frame(width: 10, height: 3)
							Text(direction.title)
						}
						.padding(.leading, 8)
					}
				}
				.font(.label)
				.foregroundStyle(Palette.steel)
				ThroughputChart(history: monitor.history, unit: unit)
					.frame(maxHeight: .infinity)
			}
			.padding(18)
			.glassCard()
		}
		.padding(.top, 44)
		.padding(.leading, 34)
		.padding(.trailing, 30)
		.padding(.bottom, 26)
		.frame(maxHeight: .infinity, alignment: .top)
	}

	private var subtitle: String {
		guard let startedAt = monitor.startedAt else {
			return "What this Mac has sent and received."
		}
		let time = startedAt.formatted(date: .omitted, time: .shortened)
		return "What this Mac has sent and received since \(time)."
	}
}

/// The bytes counted in one direction, large, with the speed right now.
private struct TotalCard: View {
	let direction: Direction
	let title: String
	let bytes: UInt64
	let speed: Double
	let unit: RateUnit

	var body: some View {
		let total = QuantityFormatter.size(bytes: bytes)
		let rate = QuantityFormatter.rate(bytesPerSecond: speed, unit: unit)
		VStack(alignment: .leading, spacing: 14) {
			HStack(spacing: 7) {
				Icon(direction.icon, size: 12, lineWidth: 2.5)
					.foregroundStyle(Palette.steel)
					.frame(width: 20, height: 20)
					.background { Circle().fill(Palette.paper.opacity(0.06)) }
				Text(title)
					.font(.label)
					.foregroundStyle(Palette.steel)
			}
			HStack(alignment: .firstTextBaseline, spacing: 5) {
				Text(total.value)
					.font(.typeface(size: 40, weight: 700))
					.tracking(-1)
					.monospacedDigit()
					.foregroundStyle(direction.color)
				Text(total.unit)
					.font(.typeface(size: 14))
					.foregroundStyle(Palette.steel)
			}
			Text("now \(rate.description)")
				.font(.label)
				.foregroundStyle(Palette.steel)
				.monospacedDigit()
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(18)
		.glassCard()
		.accessibilityElement(children: .combine)
	}
}
