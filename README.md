# TalkCue

Live captions, translation, and reply suggestions for multilingual meetings and interview practice. Bring your own notes or Q&A.

**Requires an Apple Silicon Mac (M series) with macOS 27 or later.**

[Download the preview DMG](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-arm64-preview.dmg) · [繁體中文](README.zh-Hant.md)

## Install

### Download the DMG

1. Open the DMG and drag **TalkCue** to **Applications**.
2. Open **TalkCue** from Applications.

> **Unnotarized preview.** macOS may block the first launch. If you trust the download, try opening it once, then go to **System Settings → Privacy & Security → Open Anyway**. If your Mac does not show that option, try building from source. [Apple Support](https://support.apple.com/en-us/102445)

### Build from source

Install full Xcode with the macOS 27 SDK. Download and unzip the [source release](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-source.zip), then run this from the project folder.

```sh
zsh scripts/install.zsh
```

The script installs and opens `~/Applications/TalkCue.app`.

<details>
<summary>Copy a prompt for your coding agent</summary>

```text
Install TalkCue on this Mac using the current source folder, or clone
https://github.com/TseAnLin/TalkCue.git at tag v2.5.0-preview.1.
Check for Apple Silicon, macOS 27+, and full Xcode with the macOS 27 SDK.
Read build.zsh and scripts/install.zsh, then run zsh scripts/install.zsh.
Verify the installed app opens and tell me where it is. Keep macOS
security settings as they are and let me handle permission prompts.
```

</details>

## Try it in a minute

Keep the input language set to English. Type a question at the bottom.

| Try | Type this |
| --- | --- |
| **Built-in Q&A** | What is the goal of the pilot? |
| **Meeting** · Add [Orion meeting notes](Examples/orion-meeting.md) | Who owns the Orion rollout, and what still needs approval? |
| **Interview** · Add the [sample project profile](Examples/sample-profile.txt) | How did you test the Cedar barcode scanner? |

Add sample files under **References → Add documents…**. Enable Apple Intelligence to try AI-generated replies.

## Where to use TalkCue

| Scenario | Audio source | What to bring |
| --- | --- | --- |
| **Google Meet** · Weekly call with an overseas team | The browser running Meet, such as Chrome | Project notes so you can check who owns a task or when it’s due. |
| **Zoom** · Client demo or Q&A | Zoom Workplace, or the browser if you joined on the web | A product FAQ to help answer questions about features or pricing. |
| **Microsoft Teams** · Project handoff | Microsoft Teams, or the browser if you joined on the web | A handoff document with open issues and next steps. |
| **Interview practice** · Mock interview over Meet or Zoom | The app playing the call | Your project notes or Q&A for reply suggestions when a follow-up comes up. |

## Use it in a call

1. Choose the spoken language and the subtitle language.
2. Select **Choose audio source**, pick the app playing the call, and grant macOS audio access.
3. Add PDFs with selectable text, Markdown, plain text, or folders under **References**. Use **Prompt** to adjust reply language, length, or style.

The globe menu changes the interface language. TalkCue supports English, Traditional Chinese, Japanese, Korean, Spanish, and French. The first use of a language may require a download. Selecting a browser may also capture audio from its other tabs.

## Privacy

Captions, translation, document matching, and AI replies run on your Mac. TalkCue displays replies for you to review and keeps your selected paths and prompt in local settings. Use it in calls where live assistance is allowed.

[Privacy and security](SECURITY.md) · [Build and release notes](RELEASING.md)
