import LinkrateCore
import MetalKit
import OSLog
import SwiftUI

/// The values the gauge's shader reads each frame.
///
/// Matches `GaugeUniforms` in `GaugeShader.source` field for field. Every
/// field is a `Float`, so Swift and Metal lay the two out alike.
struct GaugeUniforms {
	var width: Float
	var height: Float
	var scale: Float
	var radius: Float
	var time: Float
	var fraction: Float
	var colorMix: Float
	var activity: Float
	var pulse: Float
	var sweep: Float
	var flash: Float
	var motion: Float
}

/// What the GPU needs to draw the gauge: the device, a queue and the
/// compiled shader.
///
/// The window makes one when it first opens and keeps it, so a page that
/// comes and goes doesn't compile the shader again. Making one fails, and
/// logs why, when there's no Metal device or the shader won't compile;
/// the gauge then draws with SwiftUI.
@MainActor
final class GaugeGraphics {
	static let pixelFormat = MTLPixelFormat.bgra8Unorm

	let device: any MTLDevice
	let queue: any MTLCommandQueue
	private let pipeline: any MTLRenderPipelineState

	init?() {
		let log = Logger(subsystem: "dev.monarcode.linkrate", category: "gauge")
		guard let device = MTLCreateSystemDefaultDevice(),
			let queue = device.makeCommandQueue()
		else {
			log.error("No Metal device, so the gauge draws without the GPU")
			return nil
		}
		do {
			let library = try device.makeLibrary(
				source: GaugeShader.source, options: nil
			)
			let descriptor = MTLRenderPipelineDescriptor()
			descriptor.vertexFunction = library.makeFunction(
				name: GaugeShader.vertexFunction
			)
			descriptor.fragmentFunction = library.makeFunction(
				name: GaugeShader.fragmentFunction
			)
			descriptor.colorAttachments[0].pixelFormat = Self.pixelFormat
			pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
		} catch {
			log.error(
				"The gauge's shader didn't compile: \(error.localizedDescription, privacy: .public)"
			)
			return nil
		}
		self.device = device
		self.queue = queue
	}

	/// Draws one frame of the gauge into a render pass, over transparency.
	func draw(
		_ uniforms: GaugeUniforms,
		into pass: MTLRenderPassDescriptor,
		on commandBuffer: any MTLCommandBuffer
	) {
		pass.colorAttachments[0].loadAction = .clear
		pass.colorAttachments[0].clearColor = MTLClearColor(
			red: 0, green: 0, blue: 0, alpha: 0
		)
		guard
			let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass)
		else { return }
		var uniforms = uniforms
		encoder.setRenderPipelineState(pipeline)
		encoder.setFragmentBytes(
			&uniforms, length: MemoryLayout<GaugeUniforms>.stride, index: 0
		)
		encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
		encoder.endEncoding()
	}
}

extension EnvironmentValues {
	/// The window's gauge graphics, or `nil` where the GPU can't draw it.
	@Entry var gaugeGraphics: GaugeGraphics? = nil
}

/// The gauge, drawn on the GPU.
///
/// The view is larger than the dial by `bleed` on every side, so its glow
/// and shadow spill onto the page; the dial's layout size stays its
/// diameter.
struct MetalGauge: NSViewRepresentable {
	let graphics: GaugeGraphics
	let state: GaugeState
	/// The dial's radius, in points.
	let radius: CGFloat
	/// Whether the dial sweeps its ticks as it first appears.
	let introduces: Bool

	func makeCoordinator() -> GaugeRenderer {
		GaugeRenderer(graphics: graphics)
	}

	func makeNSView(context: Context) -> MTKView {
		let view = MTKView(frame: .zero, device: graphics.device)
		view.colorPixelFormat = GaugeGraphics.pixelFormat
		view.framebufferOnly = true
		view.preferredFramesPerSecond = 60
		view.layer?.isOpaque = false
		// The shader writes sRGB, so the lime matches the lime drawn
		// beside it on a wide-gamut display.
		(view.layer as? CAMetalLayer)?.colorspace = CGColorSpace(
			name: CGColorSpace.sRGB
		)
		view.delegate = context.coordinator
		context.coordinator.update(
			state,
			radius: radius,
			reducesMotion: context.environment.accessibilityReduceMotion,
			introduces: introduces,
			in: view
		)
		return view
	}

	func updateNSView(_ view: MTKView, context: Context) {
		context.coordinator.update(
			state,
			radius: radius,
			reducesMotion: context.environment.accessibilityReduceMotion,
			introduces: false,
			in: view
		)
	}
}

/// Draws the gauge frame by frame while anything on it moves, and stops
/// when it comes to rest.
///
/// A test keeps it drawing, for the streaks and the scanner; outside one
/// it draws only while the needle, the colour or an effect is moving.
@MainActor
final class GaugeRenderer: NSObject, MTKViewDelegate {
	private let graphics: GaugeGraphics
	private var motion = GaugeMotion()
	private var state: GaugeState?
	private var radius: CGFloat = 0
	private let clock = ContinuousClock()
	private let epoch = ContinuousClock.now

	init(graphics: GaugeGraphics) {
		self.graphics = graphics
	}

	/// Takes the page's latest state and wakes the view if it changed.
	func update(
		_ new: GaugeState,
		radius: CGFloat,
		reducesMotion: Bool,
		introduces: Bool,
		in view: MTKView
	) {
		guard
			new != state || radius != self.radius
				|| reducesMotion != motion.reducesMotion
		else { return }
		let now = clock.now
		let colorMix: Double = new.direction == .upload ? 1 : 0
		let activity: Double = new.isRunning ? 1 : 0
		if state == nil, !introduces {
			// The page was rebuilt (another section, or the window came back
			// into view), not opened: carry on from where the dial was rather
			// than swinging up from empty again.
			motion = GaugeMotion(
				fraction: new.fraction,
				colorMix: colorMix,
				activity: activity,
				reducesMotion: reducesMotion
			)
		}
		motion.reducesMotion = reducesMotion
		if let old = state {
			if new.phase == .measuring, new.readings > old.readings {
				motion.noteReading(at: now)
			}
			if new.phase == .finished, old.phase != .finished {
				motion.noteFinish(at: now)
			}
		} else if introduces {
			motion.noteAppearance(at: now)
		}
		motion.aim(fraction: new.fraction, colorMix: colorMix, activity: activity)
		state = new
		self.radius = radius
		view.isPaused = false
	}

	func draw(in view: MTKView) {
		let now = clock.now
		let frame = motion.frame(at: now)
		if let pass = view.currentRenderPassDescriptor,
			let drawable = view.currentDrawable,
			let commandBuffer = graphics.queue.makeCommandBuffer()
		{
			let size = view.bounds.size
			let uniforms = GaugeUniforms(
				width: Float(size.width),
				height: Float(size.height),
				scale: Float(
					size.width > 0 ? view.drawableSize.width / size.width : 1),
				radius: Float(radius),
				time: Float(epoch.duration(to: now) / .seconds(1)),
				frame: frame,
				reducesMotion: motion.reducesMotion
			)
			graphics.draw(uniforms, into: pass, on: commandBuffer)
			commandBuffer.present(drawable)
			commandBuffer.commit()
		}
		let keepsMoving = state?.isRunning == true && !motion.reducesMotion
		if !keepsMoving, motion.isAtRest {
			view.isPaused = true
		}
	}

	func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
		view.isPaused = false
	}
}

extension GaugeUniforms {
	/// The uniforms for one frame of motion, in a view of a given size.
	init(
		width: Float,
		height: Float,
		scale: Float,
		radius: Float,
		time: Float,
		frame: GaugeMotion.Frame,
		reducesMotion: Bool
	) {
		self.init(
			width: width,
			height: height,
			scale: scale,
			radius: radius,
			time: time,
			fraction: Float(frame.fraction),
			colorMix: Float(frame.colorMix),
			activity: Float(frame.activity),
			pulse: Float(frame.pulse),
			sweep: Float(frame.sweep),
			flash: Float(frame.flash),
			motion: reducesMotion ? 0 : 1
		)
	}
}
