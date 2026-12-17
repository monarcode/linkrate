#!/usr/bin/env bash
# Builds Linkrate and wraps it in build/Linkrate.app, signed ad hoc so it
# runs on this Mac. Pass `release` for an optimized universal build, for
# Apple silicon and Intel; `debug`, the default, builds for this Mac only.
set -euo pipefail
cd "$(dirname "$0")/.."

configuration="${1:-debug}"
app="build/Linkrate.app"

arch_flags=()
if [ "$configuration" = release ]; then
	arch_flags=(--arch arm64 --arch x86_64)
fi
# `${a[@]+…}` keeps an empty array working under `set -u` in bash 3.2.
build=(
	swift build --configuration "$configuration"
	${arch_flags[@]+"${arch_flags[@]}"}
)

"${build[@]}" --product Linkrate
bin="$("${build[@]}" --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
# SwiftPM records the deployment target as the SDK the binary was built
# with. AppKit reads that to decide which design an app gets, so an app
# that says it was built with the macOS 14 SDK keeps the old popover and
# controls on macOS 26 and later, without Liquid Glass. Record the real
# SDK, keeping the deployment target.
minimum=$(
	plutil -extract LSMinimumSystemVersion raw -o - Support/Info.plist
)
sdk=$(xcrun --sdk macosx --show-sdk-version)
xcrun vtool -set-build-version macos "$minimum" "$sdk" -replace \
	-output "$app/Contents/MacOS/Linkrate" "$bin/Linkrate"
cp Support/Info.plist "$app/Contents/Info.plist"
# The app icon, from Icon Composer's document. actool writes Assets.car,
# which macOS 26 draws with Liquid Glass, and Linkrate.icns, a flat render
# for earlier versions. Compiling a .icon needs Xcode 26 or later.
# Without a partial Info.plist to write, actool compiles nothing and still
# succeeds, so give it one, and check for the result. Its paths are
# absolute because actool resolves relative ones against the folder of an
# earlier run, not this one.
partial=$(mktemp -d)
if ! output=$(
	xcrun actool "$PWD/Support/Linkrate.icon" \
		--compile "$PWD/$app/Contents/Resources" \
		--platform macosx --minimum-deployment-target "$minimum" \
		--app-icon Linkrate --standalone-icon-behavior all \
		--output-partial-info-plist "$partial/icon.plist" \
		--output-format human-readable-text
); then
	echo "$output" >&2
	exit 1
fi
rm -r "$partial"
for icon in Assets.car Linkrate.icns; do
	if [ ! -f "$app/Contents/Resources/$icon" ]; then
		echo "error: actool didn't write $icon" >&2
		exit 1
	fi
done
# Geist and Geist Mono, with their licence (SIL Open Font License 1.1).
cp Support/Fonts/Geist.ttf Support/Fonts/GeistMono.ttf \
	Support/Fonts/Geist-OFL.txt "$app/Contents/Resources/"
plutil -lint "$app/Contents/Info.plist" >/dev/null
codesign --force --sign - --options runtime "$app"

echo "Built $app"
