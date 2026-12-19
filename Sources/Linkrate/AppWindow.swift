import AppKit
import LinkrateCore
import Observation
import SwiftUI

/// The parts of the app window, in the sidebar's order.
enum AppSection: CaseIterable, Identifiable {
	case speedTest
	case history
	case usage
	case about

	/// The sections at the top of the sidebar, and in the View menu.
	///
	/// About sits at the bottom, beside Settings.
	static let main: [AppSection] = [.speedTest, .history, .usage]

	var id: Self { self }

	var title: String {
		switch self {
		case .speedTest: "Speed Test"
		case .history: "History"
		case .usage: "Usage"
		case .about: "About"
		}
	}

	var icon: HugeIcon {
		switch self {
		case .speedTest: .dashboardSpeed02
		case .history: .history
		case .usage: .chartColumn
		case .about: .informationCircle
		}
	}
}

/// Which part of the app window is showing.
@MainActor
@Observable
final class AppNavigation {
	var section = AppSection.speedTest
	/// Whether any of the window is on screen.
	///
	/// While it isn't, the window draws nothing, so its animations stop.
	var isVisible = false
	/// Whether the speed test's dial has swept its ticks yet.
	///
	/// It sweeps once each time the window opens, not each time the window
	/// comes back into view.
	var dialHasSwept = false
}

/// Opens the app window: the speed test, history and usage, side by side
/// in one window with a sidebar.
@MainActor
final class AppWindowController {
	private let navigation = AppNavigation()
	private let model: SpeedTestModel
	private let monitor: TrafficMonitor
	private let preferences: Preferences
	private let updater: Updater
	private let openSettings: @MainActor () -> Void
	private var window: NSWindow?
	private var observers: [NSObjectProtocol] = []

	init(
		model: SpeedTestModel,
		monitor: TrafficMonitor,
		preferences: Preferences,
		updater: Updater,
		openSettings: @escaping @MainActor () -> Void
	) {
		self.model = model
		self.monitor = monitor
		self.preferences = preferences
		self.updater = updater
		self.openSettings = openSettings
	}

	/// Shows the window, at `section` when one is given.
	func show(_ section: AppSection? = nil) {
		if let section { navigation.section = section }
		navigation.isVisible = true
		// While the window is open, Linkrate is a regular app: in the Dock
		// and ⌘-Tab, with its own menus, on a desktop of its own. Otherwise
		// the window floats over whichever app was in front, even a
		// full-screen one, under that app's menus.
		guard NSApp.activationPolicy() != .regular else { return present() }
		NSApp.setActivationPolicy(.regular)
		// The change takes effect on the next turn of the run loop. A window
		// ordered in before then lands on the Space that was in front, while
		// activating moves the screen to another.
		DispatchQueue.main.async { self.present() }
	}

	/// Whether the window is open, even if covered or on another desktop.
	var isOpen: Bool { window?.isVisible ?? false }

	/// Closes the window, and Linkrate goes back to the menu bar alone.
	func close() {
		window?.close()
	}

	private func present() {
		if window == nil { window = makeWindow() }
		NSApp.activate()
		window?.makeKeyAndOrderFront(nil)
	}

	/// Follows whether the window is on screen.
	///
	/// SwiftUI keeps running a window's animations after it closes, or
	/// while it's minimised or covered, which would spend power for nothing
	/// all day.
	private func observeVisibility(of window: NSWindow) {
		let center = NotificationCenter.default
		let navigation = navigation
		observers = [
			center.addObserver(
				forName: NSWindow.didChangeOcclusionStateNotification,
				object: window,
				queue: .main
			) { [weak window] _ in
				MainActor.assumeIsolated {
					guard let window else { return }
					navigation.isVisible =
						window.isVisible && window.occlusionState.contains(.visible)
				}
			},
			center.addObserver(
				forName: NSWindow.willCloseNotification,
				object: window,
				queue: .main
			) { _ in
				MainActor.assumeIsolated {
					navigation.isVisible = false
					navigation.dialHasSwept = false
					// Back to the menu bar alone.
					NSApp.setActivationPolicy(.accessory)
				}
			},
		]
	}

	private func makeWindow() -> NSWindow {
		let content = NSHostingView(
			rootView: AppView(
				navigation: navigation,
				model: model,
				monitor: monitor,
				preferences: preferences,
				updater: updater,
				openSettings: openSettings
			)
			// Compiled here, once, rather than each time the speed test's
			// page appears.
			.environment(\.gaugeGraphics, GaugeGraphics())
		)
		let window = NSWindow(
			contentRect: NSRect(origin: .zero, size: AppView.size),
			styleMask: [
				.titled, .closable, .miniaturizable, .fullSizeContentView,
			],
			backing: .buffered,
			defer: false
		)
		// The view draws its own backdrop up to the window's edges; the
		// title stays for the Window menu and Mission Control.
		window.title = "Linkrate"
		window.titleVisibility = .hidden
		window.titlebarAppearsTransparent = true
		window.isMovableByWindowBackground = true
		window.isReleasedWhenClosed = false
		window.appearance = NSAppearance(named: .darkAqua)
		// The window has one size, so the hosting view needn't work out a
		// minimum and maximum from the content: left on, that measuring
		// runs on every frame of every animation.
		content.sizingOptions = []
		window.contentView = content
		if #available(macOS 26, *) {
			// Rounder than the corners the system gives a window without a
			// toolbar, which no public API changes: the window is clear, its
			// content is clipped to the rounder shape, and the shadow
			// follows the content.
			window.isOpaque = false
			window.backgroundColor = .clear
			content.wantsLayer = true
			content.layer?.cornerRadius = AppView.cornerRadius
			content.layer?.cornerCurve = .continuous
			content.layer?.masksToBounds = true
			// An empty toolbar moves the traffic lights in from the edge, to
			// sit in the rounder corner; it draws nothing of its own.
			window.toolbar = NSToolbar()
			window.toolbarStyle = .unified
		} else {
			window.backgroundColor = NSColor(Palette.ink)
		}
		window.center()
		observeVisibility(of: window)
		return window
	}
}

/// The app window's content: the sidebar, and the section it picks over
/// the aura.
struct AppView: View {
	/// The window's size below its title bar.
	static let size = CGSize(width: 900, height: 600)
	/// The radius of the window's corners on macOS 26 and later, where the
	/// view draws them.
	static let cornerRadius: CGFloat = 26

	let navigation: AppNavigation
	let model: SpeedTestModel
	let monitor: TrafficMonitor
	let preferences: Preferences
	let updater: Updater
	let openSettings: () -> Void
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		if navigation.isVisible {
			content
		} else {
			Palette.ink.ignoresSafeArea()
		}
	}

	private var content: some View {
		HStack(spacing: 0) {
			// The sidebar and the backdrop read the model and the monitor
			// themselves, so a new reading updates them alone rather than
			// the whole window.
			Sidebar(
				navigation: navigation,
				model: model,
				monitor: monitor,
				openSettings: openSettings
			)
			ZStack {
				page
					.id(navigation.section)
					.transition(pageTransition)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.clipped()
		}
		.background {
			AuraBackdrop(navigation: navigation, model: model)
		}
		// Fills the window, title bar included: the sidebar and the aura
		// run up behind the traffic lights.
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.foregroundStyle(Palette.paper)
		.ignoresSafeArea()
		.animation(
			reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.35),
			value: navigation.section
		)
	}

	@ViewBuilder
	private var page: some View {
		switch navigation.section {
		case .speedTest:
			SpeedTestPage(
				model: model, preferences: preferences, navigation: navigation
			)
		case .history:
			HistoryPage(
				model: model,
				unit: preferences.rateUnit,
				runTest: { navigation.section = .speedTest }
			)
		case .usage:
			UsagePage(monitor: monitor, unit: preferences.rateUnit)
		case .about:
			AboutPage(updater: updater)
		}
	}

	/// The new section rises a little into place as the old one fades, so
	/// the change reads as moving between places, not a cut.
	private var pageTransition: AnyTransition {
		if reduceMotion { return .opacity }
		return .asymmetric(
			insertion: .opacity.combined(with: .offset(y: 12)),
			removal: .opacity
		)
	}
}

/// The aura behind the window, glowing with the speed test.
private struct AuraBackdrop: View {
	let navigation: AppNavigation
	let model: SpeedTestModel

	var body: some View {
		Aura(energy: energy, isLive: model.isRunning)
	}

	/// How bright the aura glows: bright while a test runs, faint when the
	/// test is ready or done, dimmest when one fails.
	///
	/// It changes with the test's state, not with each reading: a glow that
	/// eased for 1.2 s toward every reading never came to rest.
	private var energy: Double {
		switch navigation.section {
		case .history, .about: return 0.35
		case .usage: return 0.45
		case .speedTest: break
		}
		switch model.state {
		case .ready: return 0.4
		case .finished: return 0.45
		case .failed: return 0.3
		case .running: return 1
		}
	}
}

/// The window's sidebar: the mark, the sections, and at the bottom the
/// connection, About and Settings.
private struct Sidebar: View {
	let navigation: AppNavigation
	let model: SpeedTestModel
	let monitor: TrafficMonitor
	let openSettings: () -> Void
	@Namespace private var selection

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			HStack(spacing: 10) {
				LanesMark()
					.frame(width: 32, height: 32)
					.surface(cornerRadius: 9)
				Text("Linkrate")
					.font(.typeface(size: 16, weight: 650))
			}
			.padding(.horizontal, 6)
			.accessibilityElement(children: .combine)

			VStack(spacing: 4) {
				ForEach(AppSection.main) { section in
					row(section)
				}
			}
			.padding(.top, 28)

			Spacer()

			Text(connection)
				.font(.label)
				.foregroundStyle(Palette.steel)
				.lineLimit(1)
				.padding(.horizontal, 12)
				.padding(.bottom, 12)

			row(.about)
				.padding(.bottom, 4)
			Button(action: openSettings) {
				Label("Settings", icon: .settings01)
					.font(.typeface(size: 13, weight: 550))
					.frame(maxWidth: .infinity, alignment: .leading)
			}
			.buttonStyle(SidebarButtonStyle())
		}
		.padding(.top, 52)
		.padding(.horizontal, 12)
		.padding(.bottom, 16)
		// No fill or edge of its own: the sidebar sits on the same surface
		// as the page.
		.frame(width: 210)
		.frame(maxHeight: .infinity)
	}

	private func row(_ section: AppSection) -> some View {
		SidebarRow(
			section: section,
			isSelected: navigation.section == section,
			isLive: section == .speedTest && model.isRunning,
			selection: selection
		) {
			navigation.section = section
		}
	}

	private var connection: String {
		guard let interface = monitor.primaryInterface else { return "offline" }
		return interface.displayName ?? interface.name
	}
}

/// A lime dot that sends out a slow ring, beside a section at work.
private struct LiveDot: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		ZStack {
			// The ring repeats forever. It stops with the window, which
			// drops its content while it's hidden.
			if !reduceMotion {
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
			Circle().fill(Palette.lime)
		}
		.frame(width: 7, height: 7)
	}
}

/// One section in the sidebar.
///
/// The selected row's highlight slides from row to row, so the eye follows
/// the move.
private struct SidebarRow: View {
	let section: AppSection
	let isSelected: Bool
	let isLive: Bool
	let selection: Namespace.ID
	let select: () -> Void

	var body: some View {
		Button(action: select) {
			HStack(spacing: 10) {
				Icon(section.icon, size: 18)
					.foregroundStyle(isSelected ? Palette.lime : Palette.steel)
				Text(section.title)
					.font(.typeface(size: 13.5, weight: isSelected ? 600 : 500))
					.foregroundStyle(isSelected ? Palette.paper : Palette.steel)
				Spacer(minLength: 0)
				if isLive {
					LiveDot()
						.accessibilityLabel("Test running")
				}
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 9)
			.background {
				if isSelected {
					RoundedRectangle(cornerRadius: 10, style: .continuous)
						.fill(Palette.paper.opacity(0.08))
						.overlay {
							RoundedRectangle(cornerRadius: 10, style: .continuous)
								.strokeBorder(Palette.paper.opacity(0.06), lineWidth: 1)
						}
						.matchedGeometryEffect(id: "selection", in: selection)
				}
			}
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.accessibilityAddTraits(isSelected ? .isSelected : [])
	}
}

/// A quiet sidebar button: steel, brightening on hover.
private struct SidebarButtonStyle: ButtonStyle {
	func makeBody(configuration: Configuration) -> some View {
		HoverRow(isPressed: configuration.isPressed) {
			configuration.label
		}
	}
}

private struct HoverRow<Label: View>: View {
	let isPressed: Bool
	@ViewBuilder let label: Label
	@State private var isHovered = false

	var body: some View {
		label
			.foregroundStyle(isHovered ? Palette.paper : Palette.steel)
			.padding(.horizontal, 12)
			.padding(.vertical, 9)
			.background {
				RoundedRectangle(cornerRadius: 10, style: .continuous)
					.fill(Palette.paper.opacity(isHovered ? 0.06 : 0))
			}
			.scaleEffect(isPressed ? 0.98 : 1)
			.contentShape(Rectangle())
			.onHover { isHovered = $0 }
			.animation(.easeOut(duration: 0.15), value: isHovered)
	}
}
