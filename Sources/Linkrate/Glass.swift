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
