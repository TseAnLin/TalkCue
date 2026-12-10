#!/bin/zsh
# Create a local QA image. Public distribution additionally requires Developer ID and Apple notarization.
set -euo pipefail
root=${0:A:h:h}
app="$root/.build/TalkCue.app"
[[ -d "$app" ]] || { print -u2 "Run zsh build.zsh first."; exit 1; }
codesign --verify --strict "$app"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
out="$root/dist"
mkdir -p "$out"
stage=$(mktemp -d "${TMPDIR:-/tmp}/talkcue-image.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
mkdir "$stage/volume"
ditto --norsrc --noextattr --noqtn "$app" "$stage/volume/TalkCue.app"
ditto --norsrc --noextattr --noqtn "$app/Contents/Resources/Examples" "$stage/volume/Examples"
ln -s /Applications "$stage/volume/Applications"
cp "$root"/{README.md,README.zh-Hant.md,SECURITY.md,RELEASING.md} "$stage/volume/"
codesign --verify --strict "$stage/volume/TalkCue.app"
name="TalkCue-$version-arm64-preview.dmg"
hdiutil create -quiet -fs HFS+ -format UDZO -volname "TalkCue $version" -srcfolder "$stage/volume" "$stage/$name"
hdiutil verify -quiet "$stage/$name"
mv -f "$stage/$name" "$out/$name"
print -r -- "$out/$name"
