#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
version="${1:-$(node -p 'require("./package.json").version')}"
version="${version#v}"
tag="v$version"
stop() { echo "release-ios: $1" >&2; exit 1; }

command -v gh >/dev/null || stop "install the github cli first"
gh auth status >/dev/null 2>&1 || stop "sign in with gh auth login first"
xcodebuild -version

[ -n "$(git ls-remote origin "refs/tags/$tag")" ] || stop "$tag isn't on github yet, so push the tag first"
git fetch --quiet --force origin "refs/tags/$tag:refs/tags/$tag"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM
mkdir "$work/src" "$work/check"
git archive "$tag" | tar -x -C "$work/src"

echo "building $tag"
export TEND_VERSION_NAME="$version"
TEND_VERSION_CODE="$(git rev-list --count "$tag")"
export TEND_VERSION_CODE
sh "$work/src/ios/ipa.sh" "$work/out" >"$work/log" 2>&1 || { tail -40 "$work/log"; stop "the build failed"; }

ipa="$work/out/tend-$version.ipa"
unzip -q "$ipa" -d "$work/check"
app="$work/check/Payload/Tend.app"
codesign --verify --deep --strict "$app" || stop "the signature doesn't check out"
[ "$(lipo -archs "$app/Tend")" = arm64 ] || stop "the build isn't arm64 only"
[ -d "$app/PlugIns/TendWidgets.appex" ] || stop "the widgets are missing"
[ -z "$(find "$work/check" -name '._*')" ] || stop "mac metadata got into the ipa"
[ "$(plutil -extract CFBundleShortVersionString raw "$app/Info.plist")" = "$version" ] || stop "the version inside isn't $version"

if ! gh release view "$tag" >/dev/null 2>&1; then
  if [ "$(git cat-file -t "$tag")" = tag ]; then notes=--notes-from-tag; else notes=--generate-notes; fi
  gh release create "$tag" --verify-tag --title "Tend $tag" $notes || gh release view "$tag" >/dev/null
fi
gh release upload "$tag" "$ipa" --clobber
gh release view "$tag" --json assets --jq '.assets[] | "\(.name)  \(.url)"'
