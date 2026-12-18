import LinkrateCore
import SwiftUI

/// The speed test: the dial on the left, holding the start button and then
/// the live speed, and both directions and the measurements on the right.
struct SpeedTestPage: View {
	let model: SpeedTestModel
	let preferences: Preferences
	let navigation: AppNavigation
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	private var unit: RateUnit { preferences.rateUnit }

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			VStack(alignment: .leading, spacing: 5) {
				Text("Speed Test")
					.font(.typeface(size: 26, weight: 700))
					.tracking(-0.5)
				Text(subtitle)
					.font(.typeface(size: 13))
					.foregroundStyle(Palette.steel)
					.lineLimit(1)
					.truncationMode(.middle)
			}
			Spacer(minLength: 12)
			HStack(alignment: .center, spacing: 28) {
				VStack(spacing: 16) {
					SpeedGauge(
						state: gaugeState,
						diameter: 290,
						introduces: !navigation.dialHasSwept
					) {
						dialCenter
					}
					.onAppear { navigation.dialHasSwept = true }
					status
				}
				.frame(width: 300)
				VStack(spacing: 12) {
					ForEach(Direction.allCases, id: \.self) { direction in
						DirectionCard(
							direction: direction,
							bytesPerSecond: measured(direction),
							trace: model.readings.map(direction.speed(in:)),
							tracePeak: tracePeak,
							isLive: isMeasuring(direction),
							unit: unit
						)
					}
					MeasurementsCard(result: finishedResult)
				}
			}
			Spacer(minLength: 12)
		}
		.padding(.top, 44)
		.padding(.leading, 34)
		.padding(.trailing, 30)
		.padding(.bottom, 26)
		.animation(.easeOut(duration: 0.25), value: stage)
	}

	// MARK: State

	/// The model's state without its data, so a change of stage animates
	/// and a new reading doesn't.
	private var stage: Int {
		switch model.state {
		case .ready: 0
		case .running(let progress):
			switch progress.phase {
			case .latency: 1
			case .download: 2
			case .upload: 3
			}
		case .finished: 4
		case .failed: 5
		}
	}

	/// The top of both traces' scale: the fastest reading in either
	/// direction, and at least 1 Mbps, so the acknowledgements an upload
	/// sends during the download, or a quiet connection's chatter, stay low.
	private var tracePeak: Double {
		let fastest = model.readings.reduce(0) { max($0, $1.download, $1.upload) }
		return max(fastest, SpeedTestProgress.busySpeed)
	}

	private var finishedResult: SpeedTestResult? {
		if case .finished(let result) = model.state { result } else { nil }
	}

	private var progress: SpeedTestProgress? {
		if case .running(let progress) = model.state { progress } else { nil }
	}

	private func measured(_ direction: Direction) -> Double? {
		guard let result = finishedResult else { return nil }
		return direction == .download
			? result.downloadBytesPerSecond : result.uploadBytesPerSecond
	}

	private func isMeasuring(_ direction: Direction) -> Bool {
		switch (progress?.phase, direction) {
		case (.download, .download), (.upload, .upload): true
		default: false
		}
	}

	private var subtitle: String {
		if let result = finishedResult, let server = result.server {
			if let interface = result.interface {
				return "\(server) via \(interface)"
			}
			return server
		}
		return "Against Apple's servers, with networkQuality"
	}

	// MARK: Dial

	private var gaugeState: GaugeState {
		let readings = model.readings.count
		switch model.state {
		case .ready:
			return GaugeState(
				phase: .ready, fraction: 0, direction: .download, readings: 0
			)
		case .running(let progress):
			return GaugeState(
				phase: progress.phase == .latency ? .latency : .measuring,
				fraction: SpeedGaugeScale.fraction(
					bytesPerSecond: progress.currentSpeed ?? 0
				),
				direction: progress.phase == .upload ? .upload : .download,
				readings: readings
			)
		case .finished(let result):
			return GaugeState(
				phase: .finished,
				fraction: SpeedGaugeScale.fraction(
					bytesPerSecond: result.downloadBytesPerSecond ?? 0
				),
				direction: .download,
				readings: readings
			)
		case .failed:
			return GaugeState(
				phase: .failed, fraction: 0, direction: .download,
				readings: readings
			)
		}
	}

	@ViewBuilder
	private var dialCenter: some View {
		let transition: AnyTransition =
			reduceMotion
			? .opacity : .scale(scale: 0.92).combined(with: .opacity)
		Group {
			switch model.state {
			case .ready, .failed:
				StartButton { model.start() }
			case .running(let progress):
				if let speed = progress.currentSpeed,
					let direction = Direction(progress.phase)
				{
					LiveFigure(
						quantity: QuantityFormatter.rate(
							bytesPerSecond: speed, unit: unit
						),
						direction: direction,
						color: direction.color
					)
				} else {
					VStack(spacing: 10) {
						Icon(.radioTower, size: 30)
							.foregroundStyle(Palette.lime)
						Text("latency")
							.font(.label)
							.foregroundStyle(Palette.steel)
					}
				}
			case .finished(let result):
				if let speed = result.downloadBytesPerSecond {
					LiveFigure(
						quantity: QuantityFormatter.rate(
							bytesPerSecond: speed, unit: unit
						),
						direction: .download,
						color: Palette.lime
					)
				}
			}
		}
		.id(centerKey)
		.transition(transition)
	}

	/// Which kind of content the dial holds, so swapping kinds transitions
	/// and a new reading of the same kind doesn't.
	private var centerKey: Int {
		switch model.state {
		case .ready, .failed: 0
		case .running(let progress): progress.currentSpeed == nil ? 1 : 2
		case .finished: 3
		}
	}

	// MARK: Status

	private var status: some View {
		VStack(spacing: 10) {
			VStack(spacing: 4) {
				Text(statusTitle)
					.font(.typeface(size: 16, weight: 600))
				Text(statusDetail)
					.font(.typeface(size: 12.5))
					.foregroundStyle(Palette.steel)
					.multilineTextAlignment(.center)
					.lineLimit(3)
					.fixedSize(horizontal: false, vertical: true)
			}
			.contentTransition(.opacity)
			action
		}
		.frame(maxWidth: .infinity)
	}

	@ViewBuilder
	private var action: some View {
		switch model.state {
		case .running:
			Button {
				model.stop()
			} label: {
				Label("Stop", icon: .stop)
					.font(.typeface(size: 13, weight: 550))
			}
			.panelButtonStyle()
			.controlSize(.large)
		case .finished:
			Button {
				model.startOver()
			} label: {
				Label("Start over", icon: .refresh)
					.font(.typeface(size: 13, weight: 550))
			}
			.panelButtonStyle()
			.controlSize(.large)
		case .ready, .failed:
			EmptyView()
		}
	}

	private var statusTitle: String {
		switch model.state {
		case .ready: return "Ready to test"
		case .running(let progress):
			switch progress.phase {
			case .latency: return "Measuring latency"
			case .download: return "Checking download speed"
			case .upload: return "Checking upload speed"
			}
		case .finished: return "Test complete"
		case .failed(let error):
			if case .noConnection = error { return "You're offline" }
			return "The test didn't finish"
		}
	}

	private var statusDetail: String {
		switch model.state {
		case .ready:
			return "A test runs for up to a minute and can use a few hundred MB."
		case .running:
			return "Takes up to a minute."
		case .finished(let result):
			return "Finished at "
				+ result.date.formatted(date: .omitted, time: .shortened)
		case .failed(let error):
			return error.explanation
		}
	}
}

extension Direction {
	/// The direction a phase of a test measures; `nil` for latency.
	fileprivate init?(_ phase: SpeedTestProgress.Phase) {
		switch phase {
		case .latency: return nil
		case .download: self = .download
		case .upload: self = .upload
		}
	}
}

/// The round lime button in the middle of the dial that starts a test.
private struct StartButton: View {
	let action: () -> Void
	@State private var isHovered = false

	var body: some View {
		Button(action: action) {
			Text("Start")
				.font(.typeface(size: 20, weight: 650))
				.foregroundStyle(Palette.ink)
				.frame(width: 112, height: 112)
				.background {
					// A raised lime cap: light on its upper half, an edge that
					// catches the light at the top and falls into shade below.
					Circle()
						.fill(Palette.lime)
						.overlay {
							Circle().fill(
								LinearGradient(
									colors: [.white.opacity(0.32), .white.opacity(0)],
									startPoint: .top,
									endPoint: .center
								)
							)
						}
				}
				.overlay {
					Circle().strokeBorder(
						LinearGradient(
							colors: [.white.opacity(0.7), .black.opacity(0.18)],
							startPoint: .top,
							endPoint: .bottom
						),
						lineWidth: 1.5
					)
				}
				.shadow(color: .black.opacity(0.45), radius: 6, y: 5)
				.shadow(
					color: Palette.lime.opacity(isHovered ? 0.45 : 0.2), radius: 24
				)
				.contentShape(Circle())
		}
		.buttonStyle(PressStyle())
		.scaleEffect(isHovered ? 1.04 : 1)
		.onHover { isHovered = $0 }
		.animation(.easeOut(duration: 0.18), value: isHovered)
		.accessibilityLabel("Start speed test")
	}
}

/// Pushes in a little while pressed.
struct PressStyle: ButtonStyle {
	/// How far it shrinks: wide buttons need less than round ones.
	var scale: CGFloat = 0.96

	func makeBody(configuration: Configuration) -> some View {
		configuration.label
			.scaleEffect(configuration.isPressed ? scale : 1)
			.animation(.easeOut(duration: 0.12), value: configuration.isPressed)
	}
}

/// A speed, large, with its unit and direction below.
private struct LiveFigure: View {
	let quantity: FormattedQuantity
	let direction: Direction
	let color: Color

	var body: some View {
		VStack(spacing: 4) {
			Text(quantity.value)
				.font(.typeface(size: 46, weight: 700))
				.tracking(-1.2)
				.monospacedDigit()
				.foregroundStyle(color)
				.rollingDigits()
				.animation(.easeOut(duration: 0.2), value: quantity)
			HStack(spacing: 5) {
				Icon(direction.icon, size: 11, lineWidth: 2.5)
				Text(quantity.unit)
			}
			.font(.label)
			.foregroundStyle(Palette.steel)
		}
		.accessibilityElement(children: .combine)
	}
}

/// One direction's result, with its trace through the test.
private struct DirectionCard: View {
	let direction: Direction
	let bytesPerSecond: Double?
	let trace: [Double]
	let tracePeak: Double
	let isLive: Bool
	let unit: RateUnit

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 7) {
				Icon(direction.icon, size: 12, lineWidth: 2.5)
					.foregroundStyle(isLive ? Palette.ink : Palette.steel)
					.frame(width: 20, height: 20)
					.background {
						Circle().fill(
							isLive ? direction.color : Palette.paper.opacity(0.06))
					}
				Text(direction.title)
					.font(.label)
					.foregroundStyle(Palette.steel)
				Spacer()
				if isLive {
					Text("measuring")
						.font(.label)
						.foregroundStyle(Palette.steel)
						.transition(.opacity)
				}
			}
			HStack(alignment: .lastTextBaseline, spacing: 8) {
				value
				Spacer(minLength: 8)
				Sparkline(values: trace, peak: tracePeak, color: direction.color)
					.frame(width: 120, height: 34)
			}
		}
		.padding(16)
		.glassCard()
		.animation(.easeOut(duration: 0.2), value: isLive)
		.accessibilityElement(children: .combine)
	}

	@ViewBuilder
	private var value: some View {
		if let bytesPerSecond {
			let quantity = QuantityFormatter.rate(
				bytesPerSecond: bytesPerSecond, unit: unit
			)
			HStack(alignment: .firstTextBaseline, spacing: 4) {
				Text(quantity.value)
					.font(.typeface(size: 30, weight: 700))
					.tracking(-0.8)
					.monospacedDigit()
					.foregroundStyle(direction.color)
				Text(quantity.unit)
					.font(.typeface(size: 12))
					.foregroundStyle(Palette.steel)
			}
			.transition(.opacity.combined(with: .offset(y: 6)))
		} else {
			Text("--")
				.font(.typeface(size: 30, weight: 700))
				.foregroundStyle(Palette.paper.opacity(0.2))
		}
	}
}

/// A small line of speeds over a test, with a soft fill below it.
private struct Sparkline: View {
	let values: [Double]
	/// The speed at the top of the line's box.
	let peak: Double
	let color: Color

	var body: some View {
		ZStack {
			SparkShape(values: values, peak: peak, closed: true)
				.fill(
					LinearGradient(
						colors: [color.opacity(0.22), color.opacity(0)],
						startPoint: .top,
						endPoint: .bottom
					)
				)
			SparkShape(values: values, peak: peak, closed: false)
				.stroke(
					color,
					style: StrokeStyle(
						lineWidth: 1.5, lineCap: .round, lineJoin: .round)
				)
		}
		.opacity(values.count < 2 ? 0 : 1)
		.accessibilityHidden(true)
	}
}

private struct SparkShape: Shape {
	let values: [Double]
	let peak: Double
	let closed: Bool

	func path(in rect: CGRect) -> Path {
		var path = Path()
		guard values.count >= 2 else { return path }
		let step = rect.width / CGFloat(values.count - 1)
		let points = values.enumerated().map { index, value in
			CGPoint(
				x: rect.minX + CGFloat(index) * step,
				y: rect.maxY - CGFloat(value / peak) * rect.height * 0.9
			)
		}
		path.move(to: points[0])
		for point in points.dropFirst() { path.addLine(to: point) }
		if closed {
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
			path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
			path.closeSubpath()
		}
		return path
	}
}

/// The test's other measurements, two by two.
private struct MeasurementsCard: View {
	let result: SpeedTestResult?

	var body: some View {
		Grid(horizontalSpacing: 0, verticalSpacing: 14) {
			GridRow {
				Measurement(
					label: "latency", value: result.map { latency($0.idleLatency) })
				Measurement(label: "jitter", value: result?.jitter.map(latency))
			}
			GridRow {
				Measurement(
					label: "under load",
					value: result?.downloadLoadedLatency.map(latency),
					help: result?.uploadLoadedLatency.map {
						"While uploading: \(latency($0))"
					}
				)
				Measurement(
					label: "data used",
					value: result.map {
						QuantityFormatter.size(bytes: $0.bytesUsed).description
					}
				)
			}
		}
		.padding(16)
		.glassCard()
	}

	private func latency(_ duration: Duration) -> String {
		QuantityFormatter.latency(duration).description
	}
}

private struct Measurement: View {
	let label: String
	let value: String?
	var help: String?

	var body: some View {
		VStack(alignment: .leading, spacing: 5) {
			Text(label)
				.font(.label)
				.foregroundStyle(Palette.steel)
			Text(value ?? "--")
				.font(.typeface(size: 17, weight: 600))
				.monospacedDigit()
				.foregroundStyle(
					value == nil ? Palette.paper.opacity(0.2) : Palette.paper
				)
				.contentTransition(.opacity)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.help(help ?? "")
		.accessibilityElement(children: .combine)
	}
}
