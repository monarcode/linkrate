import CoreText
import OSLog
import SwiftUI

/// Geist and Geist Mono, the panel's typefaces, shipped inside the app.
///
/// Geist sets names, values and figures; Geist Mono sets labels. Both are
/// variable fonts, so any weight from 100 to 900 comes from one file each.
enum Typeface {
	fileprivate static let sans = "Geist-Regular"
	fileprivate static let mono = "GeistMono-Regular"

	/// Makes the bundled fonts available to Linkrate.
	///
	/// Call it once at launch, before anything draws: fonts made before it
	/// fall back to the system's. When a font is missing or won't load, it
	/// logs why and the panel uses the system font in its place.
	static func register(from bundle: Bundle = .main) {
		let log = Logger(subsystem: "dev.monarcode.linkrate", category: "font")
		for name in ["Geist", "GeistMono"] {
			guard let url = bundle.url(forResource: name, withExtension: "ttf")
			else {
				log.error("\(name, privacy: .public).ttf isn't in the app bundle")
				continue
			}
			var error: Unmanaged<CFError>?
			if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
				let reason =
					error?.takeRetainedValue().localizedDescription ?? "unknown"
				log.error(
					"Couldn't load \(name, privacy: .public): \(reason, privacy: .public)"
				)
			}
		}
	}
}

extension Font {
	/// Geist at a size and weight.
	///
	/// The weight is the font's own scale, 100 to 900. Digits are tabular,
	/// so a figure that changes every second keeps its width. Falls back to
	/// the system font when Geist isn't loaded.
	static func geist(size: CGFloat, weight: Double = 400) -> Font {
		variable(Typeface.sans, size: size, weight: weight, design: .default)
	}

	/// Geist Mono at a size and weight, on the same 100 to 900 scale.
	static func geistMono(size: CGFloat, weight: Double = 400) -> Font {
		variable(Typeface.mono, size: size, weight: weight, design: .monospaced)
	}

	/// The small mono label face.
	static let label = Font.geistMono(size: 11)

	private static func variable(
		_ postScriptName: String,
		size: CGFloat,
		weight: Double,
		design: Font.Design
	) -> Font {
		let descriptor = CTFontDescriptorCreateWithAttributes(
			[
				kCTFontNameAttribute: postScriptName,
				// "wght", the weight axis, as a number.
				kCTFontVariationAttribute: [0x7767_6874: weight],
				kCTFontFeatureSettingsAttribute: [
					[
						kCTFontOpenTypeFeatureTag: "tnum",
						kCTFontOpenTypeFeatureValue: 1,
					]
				],
			] as CFDictionary
		)
		let font = CTFontCreateWithFontDescriptor(descriptor, size, nil)
		// Core Text answers a name it doesn't know with another font, so
		// check what came back.
		let family = postScriptName.prefix { $0 != "-" }
		guard (CTFontCopyPostScriptName(font) as String).hasPrefix(family)
		else {
			return .system(
				size: size, weight: Font.Weight(weight), design: design
			)
		}
		return Font(font)
	}
}

extension Font.Weight {
	/// The system weight nearest to a weight on the 100 to 900 scale.
	fileprivate init(_ weight: Double) {
		switch weight {
		case ..<150: self = .ultraLight
		case ..<250: self = .thin
		case ..<350: self = .light
		case ..<450: self = .regular
		case ..<550: self = .medium
		case ..<650: self = .semibold
		case ..<750: self = .bold
		case ..<850: self = .heavy
		default: self = .black
		}
	}
}
