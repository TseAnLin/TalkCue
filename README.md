# TalkCue

Read live captions and translations during calls on your Mac. Bring your own notes or Q&A for reply suggestions.

**[Install with a coding agent](#install-with-a-coding-agent)** · [Download the macOS preview (DMG)](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-arm64-preview.dmg) · [繁體中文](README.zh-Hant.md)

Requires an Apple Silicon Mac (M series) with macOS 27 or later.

## Install

### Install with a coding agent

Copy the prompt below into Claude Code, Codex, or Cursor on your Mac. Building from source requires full Xcode with the macOS 27 SDK.

```text
Install TalkCue on this Mac using the current source folder, or clone
https://github.com/TseAnLin/TalkCue.git at tag v2.5.0-preview.1.
Check for Apple Silicon, macOS 27+, and full Xcode with the macOS 27 SDK.
Read build.zsh and scripts/install.zsh, then run zsh scripts/install.zsh.
Verify the installed app opens and tell me where it is. Keep macOS
security settings as they are and let me handle permission prompts.
```

### Install from the DMG

Open the DMG, drag **TalkCue** to **Applications**, and open it from there.

> [!NOTE]
> **Unnotarized preview.** If macOS blocks the first launch, verify where you downloaded it and follow Apple’s instructions. [Apple Support](https://support.apple.com/en-us/102445)

<details>
<summary>Build manually in Terminal</summary>

Unzip the [source ZIP](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-source.zip). With full Xcode and the macOS 27 SDK installed, run `zsh scripts/install.zsh` from the project folder. The script installs and opens `~/Applications/TalkCue.app`.

</details>

## Use it in a call

1. **Set the languages.** Choose the language people are speaking and the one you want for subtitles.
2. **Pick the audio source.** Select **Choose audio source**, pick the app playing the call, and grant macOS audio access.
3. **Add your notes.** Under **References**, add text PDFs, Markdown, plain text, or folders.

**Which audio source to pick**

- For a **Google Meet team sync**, pick the browser running Meet. Add project notes to check owners or dates.
- For a **Zoom client Q&A**, pick Zoom Workplace. Add a product FAQ to refer to when questions come up.
- For a **Microsoft Teams handoff**, pick Teams. Add a handoff document to check open issues and next steps.
- For a **mock interview**, pick the app playing the call. Add project notes or a question bank to practice follow-ups.

For Zoom or Teams on the web, choose your browser. TalkCue may also hear audio from other tabs in that browser.

## Try it in a minute

Set the input language to English and type **What is the goal of the pilot?** at the bottom of the app. TalkCue will show the built-in answer.

<details>
<summary>Try reply suggestions with sample documents</summary>

Add one of these files under **References → Add documents…**, then type the question.

- Add the [Orion meeting notes](Examples/orion-meeting.md) and ask **Who owns the Orion rollout, and what still needs approval?**
- Add the [fictional project profile](Examples/sample-profile.txt) and ask **How did you test the Cedar barcode scanner?**

AI drafting requires Apple Intelligence. Use **Prompt** to change the reply language, length, or style.

</details>

## Languages and privacy

- **Supported languages** include English, Traditional Chinese, Japanese, Korean, Spanish, and French. Use the globe menu to change the interface language. macOS may download language assets on first use.
- Your captions, translation, document matching, and AI replies run on your Mac. Suggestions appear in TalkCue for you to review. Use it where live assistance is allowed.

[Privacy and security](SECURITY.md) · [Build and release](RELEASING.md)
