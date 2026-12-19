#!/usr/bin/env bash
# Packs build/Linkrate.app for a release: a zip, and a disk image that opens
# on the app beside a link to Applications, each with its SHA-256.
#
#   scripts/package.sh VERSION OUTPUT_DIRECTORY
#
# Build the app first, with `scripts/bundle.sh release` or `make check`.
# VERSION must match CFBundleShortVersionString in Support/Info.plist; it
# names the files Linkrate-VERSION.zip and Linkrate-VERSION.dmg.
set -euo pipefail

fail() {
	echo "error: $1" >&2
	exit 1
}

[ $# -eq 2 ] || fail "Usage: scripts/package.sh VERSION OUTPUT_DIRECTORY"
version="$1"
mkdir -p "$2"
# Absolute, because the script changes directory.
directory=$(cd "$2" && pwd)
cd "$(dirname "$0")/.."

app="build/Linkrate.app"
[ -d "$app" ] || fail "Build the app first: scripts/bundle.sh release"
bundle_version=$(
	plutil -extract CFBundleShortVersionString raw -o - \
		"$app/Contents/Info.plist"
)
[ "$bundle_version" = "$version" ] ||
	fail "The app is version $bundle_version, not $version."
for arch in arm64 x86_64; do
	lipo "$app/Contents/MacOS/Linkrate" -verify_arch "$arch" ||
		fail "The app has no $arch code: build it with scripts/bundle.sh release."
done
codesign --verify --deep --strict "$app"

zip="Linkrate-$version.zip"
dmg="Linkrate-$version.dmg"
rm -f "$directory/$zip"
ditto -c -k --sequesterRsrc --keepParent "$app" "$directory/$zip"

# The disk image holds the app and a link to /Applications, so installing
# is one drag. It's compressed with lzfse (ULFO).
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
ditto "$app" "$staging/Linkrate.app"
ln -s /Applications "$staging/Applications"
rm -f "$directory/$dmg"
# `diskutil image` replaces `hdiutil create`, which macOS 27 deprecates;
# older systems only have hdiutil.
# Both print progress; show it only when something goes wrong.
if [ -z "${LINKRATE_USE_HDIUTIL:-}" ] &&
	diskutil image create from --help >/dev/null 2>&1; then
	create=(
		diskutil image create from --format ULFO --volumeName Linkrate
		"$staging" "$directory/$dmg"
	)
else
	create=(
		hdiutil create -volname Linkrate -srcfolder "$staging" -fs HFS+
		-format ULFO "$directory/$dmg"
	)
fi
if ! output=$("${create[@]}" 2>&1); then
	echo "$output" >&2
	fail "Couldn't create $dmg."
fi
hdiutil verify -quiet "$directory/$dmg"

cd "$directory"
for file in "$zip" "$dmg"; do
	shasum -a 256 "$file" >"$file.sha256"
done
echo "Packed $directory/$zip and $directory/$dmg"
