import AppKit

/// Linkrate's menus: the app menu, View and Window.
///
/// They show while Linkrate is in the Dock, which is while its window is
/// open. Their shortcuts work whenever Linkrate is the active app, so ⌘W
/// closes Settings too. The standard items go to whichever window is in
/// front.
@MainActor
final class MainMenu: NSObject {
	let menu = NSMenu()
	private let updater: Updater
	private let openSettings: @MainActor () -> Void
	private let show: @MainActor (AppSection) -> Void

	init(
		updater: Updater,
		openSettings: @escaping @MainActor () -> Void,
		show: @escaping @MainActor (AppSection) -> Void
	) {
		self.updater = updater
		self.openSettings = openSettings
		self.show = show
		super.init()
		menu.addItem(submenu(appMenu()))
		menu.addItem(submenu(viewMenu()))
		let window = windowMenu()
		menu.addItem(submenu(window))
		NSApp.windowsMenu = window
	}

	private func appMenu() -> NSMenu {
		// macOS titles the app menu with the app's name, whatever it's
		// given here.
		let menu = NSMenu(title: "Linkrate")
		let about = item("About Linkrate", #selector(about(_:)))
		about.target = self
		menu.addItem(about)
		let update = item("Check for Updates…", #selector(checkForUpdates(_:)))
		update.target = self
		menu.addItem(update)
		menu.addItem(.separator())
		let settings = item("Settings…", #selector(settings(_:)), key: ",")
		settings.target = self
		menu.addItem(settings)
		menu.addItem(.separator())
		menu.addItem(
			item("Hide Linkrate", #selector(NSApplication.hide(_:)), key: "h")
		)
		let others = item(
			"Hide Others",
			#selector(NSApplication.hideOtherApplications(_:)),
			key: "h"
		)
		others.keyEquivalentModifierMask = [.command, .option]
		menu.addItem(others)
		menu.addItem(
			item(
				"Show All", #selector(NSApplication.unhideAllApplications(_:))
			)
		)
		menu.addItem(.separator())
		menu.addItem(
			item(
				// The app delegate closes the windows instead of quitting:
				// Linkrate quits only from its panel.
				"Close to Menu Bar", #selector(NSApplication.terminate(_:)),
				key: "q"
			)
		)
		return menu
	}

	/// The window's sections, ⌘1 to ⌘3, in the sidebar's order.
	private func viewMenu() -> NSMenu {
		let menu = NSMenu(title: "View")
		for (index, section) in AppSection.main.enumerated() {
			let item = item(
				section.title, #selector(showSection(_:)), key: "\(index + 1)"
			)
			item.target = self
			item.tag = index
			menu.addItem(item)
		}
		return menu
	}

	private func windowMenu() -> NSMenu {
		let menu = NSMenu(title: "Window")
		menu.addItem(
			item("Minimize", #selector(NSWindow.performMiniaturize(_:)), key: "m")
		)
		menu.addItem(
			item("Close", #selector(NSWindow.performClose(_:)), key: "w")
		)
		menu.addItem(.separator())
		menu.addItem(
			item("Bring All to Front", #selector(NSApplication.arrangeInFront(_:)))
		)
		return menu
	}

	@objc private func settings(_ sender: Any?) {
		openSettings()
	}

	@objc private func about(_ sender: Any?) {
		show(.about)
	}

	@objc private func checkForUpdates(_ sender: Any?) {
		updater.checkForUpdates()
	}

	@objc private func showSection(_ sender: NSMenuItem) {
		let sections = AppSection.main
		guard sections.indices.contains(sender.tag) else { return }
		show(sections[sender.tag])
	}

	private func item(
		_ title: String, _ action: Selector, key: String = ""
	) -> NSMenuItem {
		NSMenuItem(title: title, action: action, keyEquivalent: key)
	}

	private func submenu(_ menu: NSMenu) -> NSMenuItem {
		let item = NSMenuItem()
		item.submenu = menu
		return item
	}
}

extension MainMenu: NSMenuItemValidation {
	/// Check for Updates is dimmed while a check is under way.
	func validateMenuItem(_ item: NSMenuItem) -> Bool {
		item.action == #selector(checkForUpdates(_:)) ? updater.canCheck : true
	}
}
