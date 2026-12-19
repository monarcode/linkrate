import AppKit
import SwiftUI

/// Linkrate's version, its updates, and where to find out more.
struct AboutPage: View {
	@Bindable var updater: Updater

	var body: some View {
		VStack(alignment: .leading, spacing: 22) {
			identity
			updates
			links
			Spacer(minLength: 0)
			credits
		}
		.padding(.top, 44)
		.padding(.leading, 34)
		.padding(.trailing, 30)
		.padding(.bottom, 26)
		.frame(maxHeight: .infinity, alignment: .top)
	}

	private var identity: some View {
		HStack(spacing: 18) {
			Image(nsImage: NSApp.applicationIconImage)
				.resizable()
				.frame(width: 76, height: 76)
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 5) {
				Text("Linkrate")
					.font(.typeface(size: 26, weight: 700))
					.tracking(-0.5)
				Text("Your connection's speed, live in the menu bar.")
					.font(.typeface(size: 13))
					.foregroundStyle(Palette.steel)
				Text(Self.version)
					.font(.label)
					.foregroundStyle(Palette.steel)
					.monospacedDigit()
					.textSelection(.enabled)
			}
		}
		.accessibilityElement(children: .combine)
	}

	private var updates: some View {
		VStack(spacing: 0) {
			HStack(spacing: 14) {
				VStack(alignment: .leading, spacing: 3) {
					Text("Updates")
						.font(.typeface(size: 14, weight: 600))
					Text(lastChecked)
						.font(.label)
						.foregroundStyle(Palette.steel)
				}
				Spacer(minLength: 0)
				Button(action: updater.checkForUpdates) {
					Label(
						updater.canCheck ? "Check for Updates" : "Checking…",
						icon: .refresh
					)
					.font(.typeface(size: 13, weight: 550))
				}
				.panelButtonStyle()
				.controlSize(.large)
				.disabled(!updater.canCheck)
			}
			.padding(.vertical, 14)
			Hairline()
			setting("Check for updates daily", isOn: $updater.checksAutomatically)
			Hairline()
			setting(
				"Install updates automatically",
				isOn: $updater.installsAutomatically
			)
			.disabled(!updater.canInstallAutomatically)
		}
		.padding(.horizontal, 18)
		.glassCard()
	}

	/// A setting's name on the left and its switch on the right, as in the
	/// rows of Settings.
	private func setting(_ title: String, isOn: Binding<Bool>) -> some View {
		Toggle(isOn: isOn) {
			Text(title)
				.font(.typeface(size: 13))
				.frame(maxWidth: .infinity, alignment: .leading)
		}
		.toggleStyle(.switch)
		.controlSize(.small)
		// A switch that's on is lime, as in Settings.
		.tint(Palette.lime)
		.padding(.vertical, 12)
	}

	private var links: some View {
		HStack(spacing: 6) {
			AboutLink("Release notes", path: "/releases")
			AboutLink("Source code", path: "")
			AboutLink("Report a problem", path: "/issues")
		}
		.padding(.leading, -12)
	}

	private var credits: some View {
		VStack(alignment: .leading, spacing: 4) {
			if let copyright = Self.copyright {
				Text(copyright)
			}
			Text("Icons from Hugeicons. Updates by Sparkle.")
		}
		.font(.label)
		.foregroundStyle(Palette.steel)
	}

	private var lastChecked: String {
		guard let date = updater.lastChecked else { return "Not checked yet" }
		return
			"Last checked \(date.formatted(date: .abbreviated, time: .shortened))"
	}

	private static var version: String {
		let info = Bundle.main.infoDictionary
		guard let version = info?["CFBundleShortVersionString"] as? String
		else { return "Development build" }
		let build = info?["CFBundleVersion"] as? String
		return build.map { "Version \(version) (\($0))" } ?? "Version \(version)"
	}

	private static var copyright: String? {
		Bundle.main.infoDictionary?["NSHumanReadableCopyright"] as? String
	}
}

/// A link to Linkrate's GitHub repository, opened in the browser.
private struct AboutLink: View {
	let title: String
	let path: String
	@State private var isHovered = false

	init(_ title: String, path: String) {
		self.title = title
		self.path = path
	}

	var body: some View {
		if let url = URL(string: "https://github.com/monarcode/linkrate" + path) {
			Link(destination: url) {
				HStack(spacing: 5) {
					Text(title)
					Icon(.arrowUpRight01, size: 13)
				}
				.font(.typeface(size: 13, weight: 550))
				.foregroundStyle(isHovered ? Palette.paper : Palette.steel)
				.padding(.horizontal, 12)
				.padding(.vertical, 8)
				.background {
					Capsule().fill(Palette.paper.opacity(isHovered ? 0.06 : 0))
				}
				.contentShape(Capsule())
			}
			.buttonStyle(.plain)
			.onHover { isHovered = $0 }
			.animation(.easeOut(duration: 0.15), value: isHovered)
		}
	}
}
