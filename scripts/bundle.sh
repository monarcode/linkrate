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
# Geist and Geist Mono, with their licence (SIL Open Font License 1.1).
cp Support/Fonts/Geist.ttf Support/Fonts/GeistMono.ttf \
	Support/Fonts/Geist-OFL.txt "$app/Contents/Resources/"
plutil -lint "$app/Contents/Info.plist" >/dev/null
codesign --force --sign - --options runtime "$app"

echo "Built $app"
