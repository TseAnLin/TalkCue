# TalkCue
[繁體中文](README.zh-Hant.md) · [Try the examples](Examples/)

Follow a conversation in another language on your Mac. TalkCue shows live captions beside a suggested reply, using a question bank or notes you choose. Use it for a project meeting or a practice interview. Nothing is sent to the other person.

**Requires an Apple Silicon Mac running macOS 27 or later.** The interface, speech and subtitle settings support English, Traditional Chinese, Japanese, Korean, Spanish and French. AI drafting needs Apple Intelligence enabled and available on the Mac. Speech and translation may need a first-time model download. Prepared answers and typed tests work without AI drafting.

## Install

**1. Download the Mac app.** Open [TalkCue 2.5 Preview on GitHub](https://github.com/TseAnLin/TalkCue/releases/tag/v2.5.0-preview.1) and download `TalkCue-2.5-arm64-preview.dmg` under **Assets**. Open the disk image and drag TalkCue to Applications. This preview has an ad-hoc signature and has not been notarized by Apple. If macOS blocks it, use the source installer below and leave Gatekeeper on.

**2. Ask a coding agent to install from source.** Paste this into an agent that can run commands on your Mac. You’ll need full Xcode with a compatible macOS 27 SDK.

```text
Install TalkCue on this Mac. Clone https://github.com/TseAnLin/TalkCue.git at tag v2.5.0-preview.1 into a new folder, or use the source folder I already opened. Preserve local changes.
Confirm Apple Silicon, macOS 27 or newer, and full Xcode with a compatible SDK. If a prerequisite or Apple license needs my attention, tell me and stop.
Inspect build.zsh and scripts/install.zsh. From the project root run: zsh scripts/install.zsh
Check the exit status and run: codesign --verify --strict "$HOME/Applications/TalkCue.app"
Confirm the app opens and tell me the installed path. Do not use sudo, change Gatekeeper, remove quarantine, grant permissions, or upload any of my files.
```

The source installer builds locally, installs to `~/Applications/TalkCue.app` and opens it. You can also run the same command yourself. Quit a running installed copy before updating.

## Try it in a minute

You can test without joining a call. Keep English as the spoken language and type a question in the bottom field.

| Try | How | What to look for |
|---|---|---|
| Prepared answer | Type **What is the goal of the pilot?** | The included starter bank returns the answer about testing the booking form. |
| Project meeting | In **References → Add documents…**, add [orion-meeting.md](Examples/orion-meeting.md). Ask **Who owns the Orion rollout, and what still needs approval?** | Maya owns the rollout. Finance approval is still needed. |
| Interview practice | Add [sample-profile.txt](Examples/sample-profile.txt). Ask **How did you test the Cedar barcode scanner?** | The suggested answer should mention comparing scans with packing slips. The profile is fictional. |

Find the same example files in the DMG’s **Examples** folder. Import only the document for the scenario you want to try. To listen live, choose the spoken and subtitle languages, then select the app playing the conversation and allow macOS audio access. Selecting a browser can capture sound from any of its tabs. The globe menu changes the interface language independently.

## Your documents and replies

Add text PDFs, Markdown or UTF-8 text files, or choose a dedicated folder. Remove a source from **References** to stop using it. Change the question bank from its menu or edit **Prompt** to set the reply language, length or style. The confidence score estimates how well the material matches the question. Check names, dates and commitments before speaking.

Audio processing, document matching and AI drafting run locally. TalkCue has no account or analytics. It remembers selected paths, your custom prompt and preferences on this Mac. Stopping audio leaves recent results visible. Close the app to dismiss them. Use live assistance only where participants and meeting or interview rules allow it.

[Security and privacy](SECURITY.md) · [Build and release notes](RELEASING.md)
