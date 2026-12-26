#!/bin/sh
set -eu
cd "$(dirname "$0")"
out="${1:-$PWD/build}"
version="${TEND_VERSION_NAME:-1.1.1}"
mkdir -p "$out"
xcodebuild build -quiet -project Tend.xcodeproj -scheme Tend -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$out/derived" \
  CODE_SIGNING_ALLOWED=NO MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="${TEND_VERSION_CODE:-1}"
rm -rf "$out/Payload"
mkdir "$out/Payload"
cp -R "$out/derived/Build/Products/Release-iphoneos/Tend.app" "$out/Payload/"
for bundle in "$out/Payload/Tend.app/PlugIns/TendWidgets.appex" "$out/Payload/Tend.app"; do
  codesign --force --sign - --entitlements Config/Tend.entitlements "$bundle"
done
rm -f "$out/tend-$version.ipa"
(cd "$out" && ditto -c -k --norsrc --noextattr --keepParent Payload "tend-$version.ipa")
rm -rf "$out/Payload"
echo "$out/tend-$version.ipa"
