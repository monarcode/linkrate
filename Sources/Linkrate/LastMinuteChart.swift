import Charts
import LinkrateCore
import SwiftUI

/// The last minute of download and upload speeds, on a surface with a
/// label and a key.
struct LastMinuteChart: View {
	let history: ThroughputHistory
	let unit: RateUnit

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 7) {
				Icon(.pulse01, size: 13)
				Text("last minute")
				Spacer()
				HStack(spacing: 12) {
					ForEach(Direction.allCases, id: \.self) { direction in
						HStack(spacing: 5) {
							Rectangle()
								.fill(direction.color)
								.frame(width: 10, height: 2)
							Text(direction.title)
						}
					}
				}
			}
			.font(.label)
			.foregroundStyle(Palette.steel)
			ThroughputChart(history: history, unit: unit)
				.frame(height: 96)
		}
		.padding(12)
		.glassCard(cornerRadius: 18)
	}
}

/// Download and upload speeds over time, newest on the right.
///
/// A history that isn't full yet sits at the right edge, so the line runs
/// up to now.
struct ThroughputChart: View {
	let history: ThroughputHistory
	let unit: RateUnit

	private struct Point: Identifiable {
		let id: Int
		let index: Int
		let value: Double
	}

	private func points(_ direction: Direction) -> [Point] {
		let offset = history.capacity - history.samples.count
		return history.samples.enumerated().map { index, sample in
			Point(
				id: index,
				index: index + offset,
				value: direction.speed(in: sample)
			)
		}
	}

	var body: some View {
		Chart {
			ForEach(Direction.allCases, id: \.self) { direction in
				ForEach(points(direction)) { point in
					LineMark(
						x: .value("Time", point.index),
						y: .value("Speed", point.value),
						series: .value("Direction", direction.title)
					)
					// Older readings recede: each line fades in from the
					// left and reaches full colour at now.
					.foregroundStyle(
						LinearGradient(
							colors: [direction.color.opacity(0.15), direction.color],
							startPoint: .leading,
							endPoint: .trailing
						)
					)
					.interpolationMethod(.monotone)
					.lineStyle(StrokeStyle(lineWidth: 1.75, lineJoin: .round))
				}
				if let now = points(direction).last {
					nowMarker(now, color: direction.color)
				}
			}
		}
		.chartXScale(
			domain: 0...(history.capacity - 1),
			// Room for the now marker's halo before the axis labels.
			range: .plotDimension(endPadding: 10)
		)
		.chartXAxis(.hidden)
		.chartYScale(domain: 0...max(history.peak * 1.15, 1))
		.chartYAxis {
			AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) {
				value in
				AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
					.foregroundStyle(Palette.rule)
				AxisValueLabel {
					if let bytes = value.as(Double.self) {
						Text(
							QuantityFormatter.rate(
								bytesPerSecond: bytes, unit: unit
							).description
						)
						.font(.typeface(size: 10))
						.foregroundStyle(Palette.steel)
					}
				}
			}
		}
		.accessibilityLabel("Speeds over the last minute")
	}

	/// Marks the newest reading: a dot with a soft halo, so "now" is easy to
	/// find at the right edge.
	@ChartContentBuilder
	private func nowMarker(_ point: Point, color: Color) -> some ChartContent {
		PointMark(x: .value("Time", point.index), y: .value("Speed", point.value))
			.foregroundStyle(color.opacity(0.22))
			.symbolSize(110)
		PointMark(x: .value("Time", point.index), y: .value("Speed", point.value))
			.foregroundStyle(color)
			.symbolSize(22)
	}
}
