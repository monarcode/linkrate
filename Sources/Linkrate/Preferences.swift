import Foundation
import LinkrateCore
import Observation

/// How the menu bar item shows the speeds.
enum LabelStyle: String, CaseIterable {
	/// Upload above download, in small type.
	case stacked
	/// Download and upload side by side.
	case inline
	/// The icon alone. The speeds show in its tooltip and the panel.
	case iconOnly

	var title: String {
		switch self {
		case .stacked: "Stacked"
		case .inline: "Side by side"
		case .iconOnly: "Icon only"
		}
	}
}

/// The user's settings, saved in `UserDefaults`.
@MainActor
@Observable
final class Preferences {
	private enum Key {
		static let rateUnit = "rateUnit"
		static let labelStyle = "labelStyle"
		static let showsIcon = "showsIcon"
		static let updateInterval = "updateInterval"
	}

	/// The intervals the settings offer, in seconds.
	static let updateIntervals: [Double] = [1, 2, 5]

	@ObservationIgnored private let defaults: UserDefaults

	var rateUnit: RateUnit {
		didSet { defaults.set(rateUnit.rawValue, forKey: Key.rateUnit) }
	}

	var labelStyle: LabelStyle {
		didSet { defaults.set(labelStyle.rawValue, forKey: Key.labelStyle) }
	}

	var showsIcon: Bool {
		didSet { defaults.set(showsIcon, forKey: Key.showsIcon) }
	}

	/// Seconds between readings.
	var updateInterval: Double {
		didSet { defaults.set(updateInterval, forKey: Key.updateInterval) }
	}

	init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
		rateUnit =
			defaults.string(forKey: Key.rateUnit).flatMap(RateUnit.init)
			?? .bytes
		labelStyle =
			defaults.string(forKey: Key.labelStyle).flatMap(LabelStyle.init)
			?? .stacked
		showsIcon = defaults.object(forKey: Key.showsIcon) as? Bool ?? true
		let interval = defaults.double(forKey: Key.updateInterval)
		updateInterval =
			Self.updateIntervals.contains(interval) ? interval : 1
	}
}
