// swift-tools-version: 6.0

import PackageDescription

let package = Package(
	name: "Linkrate",
	platforms: [.macOS(.v14)],
	products: [
		.executable(name: "Linkrate", targets: ["Linkrate"])
	],
	targets: [
		.target(name: "LinkrateCore"),
		.executableTarget(
			name: "Linkrate",
			dependencies: ["LinkrateCore"]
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
