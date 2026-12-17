import Foundation

/// How speeds are shown: in bits per second, as ISPs quote them, or in
/// bytes per second, as file sizes are.
public enum RateUnit: String, CaseIterable, Sendable {
	/// Bits per second: bps, Kbps, Mbps, Gbps.
	case bits
	/// Bytes per second: B/s, KB/s, MB/s, GB/s.
	case bytes

	fileprivate var rateSymbols: [String] {
		switch self {
		case .bits: ["bps", "Kbps", "Mbps", "Gbps", "Tbps"]
		case .bytes: ["B/s", "KB/s", "MB/s", "GB/s", "TB/s"]
		}
	}
}

/// A speed or size split into its number and its unit, such as `12.3` and
/// `MB/s`, so they can be laid out apart.
public struct FormattedQuantity: Sendable, Equatable,
	CustomStringConvertible
{
	/// The number, such as `12.3`.
	public var value: String
	/// The unit, such as `MB/s`.
	public var unit: String

	public var description: String { "\(value) \(unit)" }
}

/// Formats speeds and sizes in at most three digits, with decimal (SI)
/// units, as Activity Monitor and speed tests do.
///
/// Values under 100 keep one decimal (`1.5`, `12.3`), larger ones none
/// (`123`), and the base unit never has decimals (`512 B/s`). The number
/// is never wider than four characters, so a label sized for the widest
/// unit doesn't move as speeds change.
public enum QuantityFormatter {
	/// Every unit a speed can be shown in, for sizing a label.
	public static func rateSymbols(for unit: RateUnit) -> [String] {
		unit.rateSymbols
	}

	/// Formats a speed given in bytes per second.
	public static func rate(
		bytesPerSecond: Double,
		unit: RateUnit,
		locale: Locale = .current
	) -> FormattedQuantity {
		let value = unit == .bits ? bytesPerSecond * 8 : bytesPerSecond
		return scaled(value, symbols: unit.rateSymbols, locale: locale)
	}

	/// Formats a size given in bytes, such as a day's downloads.
	public static func size(
		bytes: UInt64,
		locale: Locale = .current
	) -> FormattedQuantity {
		scaled(
			Double(bytes),
			symbols: ["B", "KB", "MB", "GB", "TB"],
			locale: locale
		)
	}

	private static func scaled(
		_ value: Double,
		symbols: [String],
		locale: Locale
	) -> FormattedQuantity {
		var value = value.isFinite ? max(value, 0) : 0
		var index = 0
		// 999.5 rounds to 1000, which needs the next unit up.
		while value >= 999.5 && index < symbols.count - 1 {
			value /= 1000
			index += 1
		}
		// 99.95 rounds to 100.0, which is five characters wide.
		let decimals = index == 0 || value >= 99.95 ? 0 : 1
		let text = value.formatted(
			.number
				.precision(.fractionLength(decimals))
				.grouping(.never)
				.locale(locale)
		)
		return FormattedQuantity(value: text, unit: symbols[index])
	}
}
