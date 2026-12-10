#!/bin/zsh
set -euo pipefail
umask 022
root=${0:A:h}
cd "$root"
[[ "$(uname -m)" == arm64 && "$(sw_vers -productVersion | cut -d. -f1)" -ge 27 ]] || { print -u2 "TalkCue requires Apple Silicon and macOS 27 or later."; exit 1; }
developer=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
swiftc="$developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
[[ -x "$swiftc" && -d "$sdk" ]] || { print -u2 "Install full Xcode with the macOS 27 SDK, or set DEVELOPER_DIR."; exit 1; }
[[ ! -L .build ]] || { print -u2 "Refusing a linked build directory."; exit 1; }
mkdir -p .build
stage=$(mktemp -d "$root/.build/build.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app="$stage/TalkCue.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Examples"
cp Info.plist "$app/Contents/"
cp Phrasefold.icns "$app/Contents/Resources/"
cp -R Localization/*.lproj "$app/Contents/Resources/"
cp Examples/{starter-questions.md,orion-meeting.md,sample-profile.txt} "$app/Contents/Resources/Examples/"
"$swiftc" -O -swift-version 5 -enable-bare-slash-regex -target arm64-apple-macosx27.0 \
  -sdk "$sdk" -module-cache-path "$stage/cache" -file-prefix-map "$root=TalkCue" \
  ImportLimits.swift PaneSplit.swift InterfaceLanguage.swift ReplySupport.swift QuestionBank.swift LiveCaptions.swift InterviewAnswerer.swift InterviewContext.swift \
  AppAudioCapture.swift InterviewSession.swift PhrasefoldStyle.swift InterviewCue.swift -o "$app/Contents/MacOS/InterviewCue"
if [[ -n "${TALKCUE_SIGN_IDENTITY:-}" ]]; then
  codesign --force --options runtime --timestamp --sign "$TALKCUE_SIGN_IDENTITY" "$app"
else
  codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"
# Move the complete bundle into place. Never merge new code into an older bundle.
if [[ -e .build/TalkCue.app || -L .build/TalkCue.app ]]; then mv .build/TalkCue.app "$stage/previous.app"; fi
mv "$app" .build/TalkCue.app || { [[ ! -e "$stage/previous.app" ]] || mv "$stage/previous.app" .build/TalkCue.app; exit 1; }
print -r -- "$root/.build/TalkCue.app"
