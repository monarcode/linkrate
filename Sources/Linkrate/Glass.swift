import AppKit
import SwiftUI

// Liquid Glass is macOS 26 and later. On macOS 14 and 15 these fall back to
// the controls those versions use, so the panel looks native on each.

extension EnvironmentValues {
	/// Whether panel controls use Liquid Glass where the system has it.
	///
	/// Offline renders turn it off: `ImageRenderer` leaves glass views out,
	/// so a render shows the layout only with the fallback controls.
	@Entry var usesGlass = true
}

extension View {
	/// Glass buttons, or bordered ones before macOS 26.
	func panelButtonStyle() -> some View {
		modifier(PanelButtonStyle())
	}
}

private struct PanelButtonStyle: ViewModifier {
	@Environment(\.usesGlass) private var usesGlass

	func body(content: Content) -> some View {
		if #available(macOS 26, *), usesGlass {
			content.buttonStyle(.glass)
		} else {
			content.buttonStyle(.bordered)
		}
	}
}

/// A dark window for one of Linkrate's views, sized to fit it, with glass
/// behind it on macOS 26 and later, as the panel has.
@MainActor
func makePanelWindow(title: String, content: NSView) -> NSWindow {
	let window = NSWindow(
		contentRect: NSRect(origin: .zero, size: content.fittingSize),
		styleMask: [.titled, .closable, .fullSizeContentView],
		backing: .buffered,
		defer: false
	)
	window.title = title
	window.isReleasedWhenClosed = false
	window.appearance = NSAppearance(named: .darkAqua)
	if #available(macOS 26, *) {
		// The window is clear so the glass, not the window's own fill,
		// shows through.
		let glass = NSGlassEffectView()
		glass.contentView = content
		window.contentView = glass
		window.isOpaque = false
		window.backgroundColor = .clear
		window.titlebarAppearsTransparent = true
	} else {
		window.contentView = content
	}
	window.center()
	return window
}
