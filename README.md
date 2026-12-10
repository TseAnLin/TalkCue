# TalkCue

TalkCue is a Mac app that helps you follow calls in another language. In a meeting or practice interview, it shows what people say as captions and translates them into the language you choose. Add your own notes and it can suggest a reply.

**[Install with a coding agent](#install-with-a-coding-agent)** · [Download DMG](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-arm64-preview.dmg) · [繁體中文](README.zh-Hant.md)

Requires an Apple Silicon Mac with macOS 27 or later.

## Install

### Install with a coding agent

Paste this into **Claude Code, Codex, or Cursor** on your Mac. The build requires full Xcode with the macOS 27 SDK.

```text
Install TalkCue on this Mac. Use the current source folder or clone
https://github.com/TseAnLin/TalkCue.git at tag v2.5.0-preview.1.
Check for Apple Silicon, macOS 27+, and full Xcode with the macOS 27 SDK.
Read build.zsh and scripts/install.zsh, then run zsh scripts/install.zsh.
Confirm the app opens and tell me where it was installed.
Keep macOS security settings as they are. Let me handle permission prompts.
```

### Install from the DMG

Open the DMG, drag TalkCue to **Applications**, and open it.

> [!NOTE]
> This preview is unnotarized. macOS may block the first launch. [Apple’s instructions](https://support.apple.com/en-us/102445)

<details>
<summary>Install from Terminal</summary>

With Xcode installed, unzip the [source ZIP](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-source.zip) and run `zsh scripts/install.zsh` from the project folder.

</details>

## Quick test

Set the input to English and type **What is the goal of the pilot?** at the bottom of TalkCue. The built-in Q&A will show an answer.

<details>
<summary>Try with sample documents</summary>

Choose **References → Add documents…**. Try one of these samples.

- [Orion meeting notes](Examples/orion-meeting.md) · Who owns the Orion rollout, and what still needs approval?
- [Fictional project profile](Examples/sample-profile.txt) · How did you test the Cedar barcode scanner?

AI drafting uses Apple Intelligence. Change the reply language or style under **Prompt**.

</details>

## Use it in a call

1. Set the spoken language and subtitle language.
2. Click **Choose audio source**, select the app playing the call, and allow audio capture.
3. For reply suggestions, add searchable PDFs, Markdown, text files, or folders under **References**.

- **Google Meet** · Select your browser. Add project notes for a team sync.
- **Zoom** · Select Zoom Workplace. Add a product FAQ for client Q&A.
- **Microsoft Teams** · Select Teams. Add handoff notes for a project meeting.
- **Mock interview** · Select the calling app. Add project notes or a question bank.

For web calls, select the browser. Audio from its other tabs may also come through.

## Languages and privacy

English, Traditional Chinese, Japanese, Korean, Spanish, and French. Use the globe menu to switch the interface language.

Captions, translation, document matching, and AI replies run on your Mac. [Privacy and security](SECURITY.md) · [Build and release](RELEASING.md)
