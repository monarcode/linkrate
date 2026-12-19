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
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" \
	"$app/Contents/Frameworks"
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
# Sparkle, which installs updates, is a framework beside the binary.
# SwiftPM's binary looks for frameworks only beside itself, not in
# Contents/Frameworks, where an app keeps them.
if [ ! -d "$bin/Sparkle.framework" ]; then
	echo "error: the build has no Sparkle.framework in $bin" >&2
	exit 1
fi
ditto "$bin/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
xcrun install_name_tool -add_rpath @executable_path/../Frameworks \
	"$app/Contents/MacOS/Linkrate"
# SwiftPM also adds the build's own folders and Xcode's toolchain, paths on
# this Mac only, and searched before the app's own frameworks. A Sparkle
# planted at one of them would load in its place, so remove them; the
# system's /usr/lib/swift stays.
xcrun otool -l "$app/Contents/MacOS/Linkrate" |
	awk '$1 == "path" && $2 ~ /^\// && $2 != "/usr/lib/swift" { print $2 }' |
	sort -u |
	while read -r rpath; do
		xcrun install_name_tool -delete_rpath "$rpath" \
			"$app/Contents/MacOS/Linkrate" 2>/dev/null
	done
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
# The licences of the Hugeicons outlines the app draws, and of Sparkle.
cp Support/Hugeicons-LICENSE.txt Support/Sparkle-LICENSE.txt \
	"$app/Contents/Resources/"
plutil -lint "$app/Contents/Info.plist" >/dev/null

# Signed ad hoc, from the inside out, as Sparkle's documentation does it:
# with a Developer ID, the same calls take its name in place of `-`.
sign() {
	local output
	if ! output=$(codesign --force --sign - --options runtime "$@" 2>&1); then
		echo "$output" >&2
		exit 1
	fi
}
sparkle="$app/Contents/Frameworks/Sparkle.framework/Versions/B"
sign "$sparkle/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$sparkle/XPCServices/Downloader.xpc"
sign "$sparkle/Autoupdate" "$sparkle/Updater.app"
sign "$app/Contents/Frameworks/Sparkle.framework"
# A hardened app loads only frameworks signed by its own team, and an ad
# hoc signature has none, so the app makes an exception for Sparkle. Drop
# it once Linkrate is signed with a Developer ID.
sign --entitlements Support/Linkrate.entitlements "$app"
codesign --verify --deep --strict "$app"

echo "Built $app"
