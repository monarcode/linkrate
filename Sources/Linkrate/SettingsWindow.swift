import AppKit
import LinkrateCore
import ServiceManagement
import SwiftUI

/// Opens the settings window.
///
/// Linkrate has no Dock icon or menu bar menus, so it opens the window
/// itself rather than through a SwiftUI `Settings` scene.
@MainActor
final class SettingsWindowController {
	private let preferences: Preferences
	private var window: NSWindow?

	init(preferences: Preferences) {
		self.preferences = preferences
	}

	func show() {
		if window == nil {
			window = makeWindow()
		}
		NSApp.activate()
		window?.makeKeyAndOrderFront(nil)
	}

	private func makeWindow() -> NSWindow {
		let content = NSHostingView(
			rootView: SettingsView(preferences: preferences)
		)
		let window = NSWindow(
			contentRect: NSRect(origin: .zero, size: content.fittingSize),
			styleMask: [.titled, .closable, .fullSizeContentView],
			backing: .buffered,
			defer: false
		)
		window.title = "Linkrate Settings"
		window.isReleasedWhenClosed = false
		window.appearance = NSAppearance(named: .darkAqua)
		if #available(macOS 26, *) {
			// Glass behind the whole window, as the panel has. The window is
			// clear so the glass, not the window's own fill, shows through.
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
}

private struct SettingsView: View {
	@Bindable var preferences: Preferences
	@State private var launchAtLogin = LaunchAtLogin.isEnabled
	@State private var launchError: String?

	var body: some View {
		Form {
			Section("Menu bar") {
				Picker("Speeds in", selection: $preferences.rateUnit) {
					Text("Bytes (MB/s)").tag(RateUnit.bytes)
					Text("Bits (Mbps)").tag(RateUnit.bits)
				}
				Picker("Style", selection: $preferences.labelStyle) {
					ForEach(LabelStyle.allCases, id: \.self) { style in
						Text(style.title).tag(style)
					}
				}
				Toggle("Show icon", isOn: $preferences.showsIcon)
					.disabled(preferences.labelStyle == .iconOnly)
				Picker("Update every", selection: $preferences.updateInterval) {
					ForEach(Preferences.updateIntervals, id: \.self) { seconds in
						Text(seconds == 1 ? "second" : "\(Int(seconds)) seconds")
							.tag(seconds)
					}
				}
			}
			Section("General") {
				Toggle("Open at login", isOn: $launchAtLogin)
					.onChange(of: launchAtLogin) { _, enabled in
						setLaunchAtLogin(enabled)
					}
				if let launchError {
					Text(launchError)
						.font(.callout)
						.foregroundStyle(.red)
				}
			}
			Section {
				LabeledContent("Version", value: Self.version)
			}
		}
		.formStyle(.grouped)
		// Let the window's glass show between the sections.
		.scrollContentBackground(.hidden)
		// A switch that's on is lime, as on the sites.
		.tint(Palette.lime)
		.font(.geist(size: 13))
		.frame(width: 420)
		.fixedSize()
	}

	private func setLaunchAtLogin(_ enabled: Bool) {
		do {
			try LaunchAtLogin.set(enabled)
			launchError = nil
		} catch {
			launchError = "Couldn't change this: \(error.localizedDescription)"
			launchAtLogin = LaunchAtLogin.isEnabled
		}
	}

	private static var version: String {
		let info = Bundle.main.infoDictionary
		let version = info?["CFBundleShortVersionString"] as? String
		return version ?? "development build"
	}
}

/// Opening Linkrate at login, through the system's login items.
private enum LaunchAtLogin {
	static var isEnabled: Bool {
		SMAppService.mainApp.status == .enabled
	}

	static func set(_ enabled: Bool) throws {
		if enabled {
			try SMAppService.mainApp.register()
		} else {
			try SMAppService.mainApp.unregister()
		}
	}
}
