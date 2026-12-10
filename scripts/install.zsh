#!/bin/zsh
# Builds the checked-out source, verifies the bundle and installs for this user.
set -euo pipefail
root=${0:A:h:h}
[[ $# == 0 || ( $# == 1 && $1 == --no-open ) ]] || { print -u2 "Usage: zsh scripts/install.zsh [--no-open]"; exit 2; }
target_dir="${TALKCUE_INSTALL_DIR:-$HOME/Applications}"
target="$target_dir/TalkCue.app"
[[ ! -L "$target" && ! -L "$target_dir" ]] || { print -u2 "Refusing a linked installation target."; exit 1; }
if [[ -e "$target" ]]; then
  id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$target/Contents/Info.plist" 2>/dev/null || true)
  [[ "$id" == app.talkcue.desktop ]] || { print -u2 "A different app is already named TalkCue.app. Nothing was replaced."; exit 1; }
  if pgrep -fx "$target/Contents/MacOS/InterviewCue" >/dev/null; then print -u2 "Quit the installed TalkCue and run again."; exit 1; fi
fi
zsh "$root/build.zsh"
mkdir -p "$target_dir"
stage=$(mktemp -d "$target_dir/.talkcue-install.XXXXXX")
trap 'rmdir "$stage" 2>/dev/null || true' EXIT
ditto "$root/.build/TalkCue.app" "$stage/TalkCue.app"
codesign --verify --strict "$stage/TalkCue.app"
if [[ -e "$target" ]]; then mv "$target" "$stage/previous.app"; fi
mv "$stage/TalkCue.app" "$target" || { [[ ! -e "$stage/previous.app" ]] || mv "$stage/previous.app" "$target"; exit 1; }
if [[ -e "$stage/previous.app" ]]; then rm -rf -- "$stage/previous.app"; fi
print -r -- "Installed: $target"
if [[ "${1:-}" != --no-open ]]; then open "$target"; fi
