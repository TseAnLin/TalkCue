#!/bin/zsh
# Allowlist shipping sources so caches, build products, local files and Git history stay out.
set -euo pipefail
root=${0:A:h:h}
cd "$root"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
mkdir -p dist
temp=$(mktemp -d "${TMPDIR:-/tmp}/talkcue-src.XXXXXX")
trap 'rm -rf -- "$temp"' EXIT
export COPYFILE_DISABLE=1
files=(.gitignore README.md README.zh-Hant.md RELEASING.md SECURITY.md build.zsh Info.plist Phrasefold.icns
       AppAudioCapture.swift ImportLimits.swift InterfaceLanguage.swift InterviewAnswerer.swift InterviewContext.swift
       InterviewCue.swift InterviewSession.swift LiveCaptions.swift PaneSplit.swift PhrasefoldStyle.swift QuestionBank.swift ReplySupport.swift
       Examples/{starter-questions.md,orion-meeting.md,sample-profile.txt} scripts/{install,package,source-archive}.zsh tests/{check.zsh,Checks.swift}
       Localization/{en,es,fr,ja,ko,zh-Hant}.lproj/{Localizable,InfoPlist}.strings)
for name in "${files[@]}"; do
  [[ -f "$name" && ! -L "$name" && "${name:A}" == "$root/$name" ]] || { print -u2 "Unexpected or missing source file: $name"; exit 1; }
  mkdir -p "$temp/TalkCue/${name:h}"
  cp -pX "$name" "$temp/TalkCue/$name"
done
(cd "$temp"; /usr/bin/zip -Xqr "TalkCue-$version-source.zip" TalkCue)
mv -f "$temp/TalkCue-$version-source.zip" dist/
print -r -- "$root/dist/TalkCue-$version-source.zip"
