#!/usr/bin/env bash
# Signs a release's zip for Sparkle and writes the appcast that offers it.
#
#   scripts/appcast.sh VERSION DIRECTORY DOWNLOAD_URL < private-key
#
# DIRECTORY holds Linkrate-VERSION.zip from scripts/package.sh and
# release-notes.md from scripts/prepare-release.sh; appcast.xml is written
# beside them. DOWNLOAD_URL is where the release's files will be, such as
# https://github.com/monarcode/linkrate/releases/download/v0.2.0. The private
# EdDSA key comes on standard input, so it never touches the disk.
#
# The signature is checked against SUPublicEDKey in build/Linkrate.app, the
# app being released: an update signed with any other key would be refused
# by every copy of Linkrate it's offered to.
set -euo pipefail

fail() {
	echo "error: $1" >&2
	exit 1
}

[ $# -eq 3 ] ||
	fail "Usage: scripts/appcast.sh VERSION DIRECTORY DOWNLOAD_URL < private-key"
version="$1"
directory="$2"
url="$3"
cd "$(dirname "$0")/.."

zip="$directory/Linkrate-$version.zip"
notes="$directory/release-notes.md"
info="build/Linkrate.app/Contents/Info.plist"
[ -f "$zip" ] || fail "No $zip: run scripts/package.sh first."
[ -f "$notes" ] || fail "No $notes: run scripts/prepare-release.sh first."
[ -f "$info" ] || fail "Build the app first: scripts/bundle.sh release"

# The tools come with the Sparkle package, which `swift build` fetches.
sign_update=.build/artifacts/sparkle/Sparkle/bin/sign_update
[ -x "$sign_update" ] || fail "No $sign_update: run swift build first."

plist() { plutil -extract "$1" raw -o - "$info"; }
[ "$(plist CFBundleShortVersionString)" = "$version" ] ||
	fail "The app is version $(plist CFBundleShortVersionString), not $version."
build=$(plist CFBundleVersion)
minimum=$(plist LSMinimumSystemVersion)
public_key=$(plist SUPublicEDKey)

signature=$("$sign_update" --ed-key-file - -p "$zip")
[ -n "$signature" ] || fail "sign_update printed no signature."
xcrun swift scripts/check-signature.swift "$public_key" "$signature" "$zip" ||
	fail "The key doesn't match SUPublicEDKey in Info.plist."

# Release notes are Markdown, which Sparkle shows on macOS 12 and later.
escape() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }
length=$(stat -f %z "$zip")
date=$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")
{
	cat <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
	<channel>
		<title>Linkrate</title>
		<item>
			<title>Linkrate $version</title>
			<pubDate>$date</pubDate>
			<sparkle:version>$build</sparkle:version>
			<sparkle:shortVersionString>$version</sparkle:shortVersionString>
			<sparkle:minimumSystemVersion>$minimum</sparkle:minimumSystemVersion>
			<description sparkle:format="markdown">
XML
	escape <"$notes"
	cat <<XML
			</description>
			<enclosure url="$url/Linkrate-$version.zip" length="$length" type="application/octet-stream" sparkle:edSignature="$signature" />
		</item>
	</channel>
</rss>
XML
} >"$directory/appcast.xml"
xmllint --noout "$directory/appcast.xml"
echo "Wrote $directory/appcast.xml for Linkrate $version (build $build)"
