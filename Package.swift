// swift-tools-version: 6.0

import PackageDescription

let package = Package(
	name: "Linkrate",
	platforms: [.macOS(.v14)],
	products: [
		.executable(name: "Linkrate", targets: ["Linkrate"])
	],
	dependencies: [
		// In-app updates. Package.resolved pins the version a release ships.
		.package(
			url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0")
	],
	targets: [
		.target(name: "LinkrateCore"),
		.executableTarget(
			name: "Linkrate",
			dependencies: [
				"LinkrateCore",
				.product(name: "Sparkle", package: "Sparkle"),
			]
		),
		.testTarget(
			name: "LinkrateCoreTests",
			dependencies: ["LinkrateCore"],
			// Saved output of real networkQuality runs, so the speed test is
			// tested without spending data.
			resources: [.copy("Fixtures")]
		),
	]
)
