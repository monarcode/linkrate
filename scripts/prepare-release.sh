#!/usr/bin/env bash
# Checks that a version is ready to release, and writes its notes.
#
#   scripts/prepare-release.sh VERSION OUTPUT_DIRECTORY
#
# VERSION is 0.1.0, 0.2.0-rc.0 or 0.2.0-alpha.3, without a v prefix. It must
# match CFBundleShortVersionString in Support/Info.plist, CFBundleVersion
# must be higher than every earlier release's, and CHANGELOG.md must have
# exactly one `## VERSION` heading with notes under it. Writes
# release-notes.md, and release.json with the tag and the prerelease flag,
# which the Release workflow reads.
set -euo pipefail
cd "$(dirname "$0")/.."

fail() {
	echo "error: $1" >&2
	exit 1
}

[ $# -eq 2 ] ||
	fail "Usage: scripts/prepare-release.sh VERSION OUTPUT_DIRECTORY"
version="$1"
directory="$2"

number='(0|[1-9][0-9]*)'
release="^$number\.$number\.$number(-(alpha|beta|rc)\.$number)?$"
stable="^$number\.$number\.$number$"

[[ "$version" =~ $release ]] ||
	fail "Use a version such as 0.1.0, 0.2.0-rc.0 or 0.2.0-alpha.3, without a v prefix."

bundle_version=$(
	plutil -extract CFBundleShortVersionString raw -o - Support/Info.plist
)
[ "$bundle_version" = "$version" ] ||
	fail "Version must match CFBundleShortVersionString in Support/Info.plist ($bundle_version)."

# Sparkle offers an update only when its CFBundleVersion is higher than the
# running app's, so a release that forgets to raise it reaches no one.
build=$(plutil -extract CFBundleVersion raw -o - Support/Info.plist)
[[ "$build" =~ ^[1-9][0-9]*$ ]] ||
	fail "CFBundleVersion in Support/Info.plist must be a whole number ($build)."
for tag in $(git tag --list 'v*'); do
	released=$(
		git show "$tag:Support/Info.plist" |
			plutil -extract CFBundleVersion raw -o - - 2>/dev/null || true
	)
	if [[ "$released" =~ ^[0-9]+$ ]] && [ "$build" -le "$released" ]; then
		fail "CFBundleVersion must be higher than $tag's ($released), not $build."
	fi
done

headings=$(grep -c -x "## $version" CHANGELOG.md || true)
[ "$headings" -eq 1 ] ||
	fail "CHANGELOG.md must contain exactly one heading for this version."

# The lines after `## VERSION`, up to the next `## ` heading.
notes=$(
	awk -v heading="## $version" '
		$0 == heading { found = 1; next }
		found && /^## / { exit }
		found { print }
	' CHANGELOG.md | sed -e '/./,$!d'
)
[ -n "$(printf '%s' "$notes" | tr -d '[:space:]')" ] ||
	fail "Release notes must not be empty."

prerelease=true
if [[ "$version" =~ $stable ]]; then prerelease=false; fi

mkdir -p "$directory"
printf '%s\n' "$notes" >"$directory/release-notes.md"
cat >"$directory/release.json" <<EOF
{
  "version": "$version",
  "tag": "v$version",
  "prerelease": $prerelease
}
EOF

echo "Ready to release v$version (prerelease: $prerelease)."
