import SwiftUI

// Liquid Glass is macOS 26 and later. On macOS 14 and 15 these fall back to
// the materials those versions use, so the panel looks native on each.

/// Groups glass shapes so they blend into each other as they move and
/// share one sampling region, as Liquid Glass expects of neighbours.
struct GlassGroup<Content: View>: View {
	var spacing: CGFloat?
	@ViewBuilder var content: Content

	var body: some View {
		if #available(macOS 26, *) {
			GlassEffectContainer(spacing: spacing) { content }
		} else {
			content
		}
	}
}

extension View {
	/// A rounded glass card, tinted faintly, or a plain fill before macOS 26.
	func cardBackground(tint: Color) -> some View {
		modifier(CardBackground(tint: tint))
	}

	/// Glass buttons, or borderless ones before macOS 26.
	@ViewBuilder
	func panelButtonStyle() -> some View {
		if #available(macOS 26, *) {
			buttonStyle(.glass)
		} else {
			buttonStyle(.borderless)
		}
	}
}

private struct CardBackground: ViewModifier {
	let tint: Color

	func body(content: Content) -> some View {
		if #available(macOS 26, *) {
			content.glassEffect(
				.regular.tint(tint.opacity(0.15)),
				in: .rect(cornerRadius: 14)
			)
		} else {
			content.background(
				.quaternary.opacity(0.5), in: .rect(cornerRadius: 8)
			)
		}
	}
}
