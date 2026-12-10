#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
developer=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
output=$(mktemp -d "${TMPDIR:-/tmp}/talkcue-tests.XXXXXX")
trap 'rm -rf -- "$output"' EXIT
"$developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -swift-version 5 -enable-bare-slash-regex \
  -target arm64-apple-macosx27.0 -sdk "$developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" \
  -module-cache-path "${TMPDIR:-/tmp}/talkcue-swift-tests-cache" \
  ImportLimits.swift PaneSplit.swift InterfaceLanguage.swift ReplySupport.swift QuestionBank.swift InterviewContext.swift InterviewAnswerer.swift LiveCaptions.swift AppAudioCapture.swift InterviewSession.swift tests/Checks.swift -o "$output/TalkCueChecks"
"$output/TalkCueChecks" "$@"
