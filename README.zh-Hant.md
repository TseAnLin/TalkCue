# TalkCue

TalkCue 是一款幫你聽懂外語通話的 Mac App。開會或練習面試時，它會把對方說的話變成字幕，再翻成你選的語言。你也可以加入自己的筆記，讓它建議你怎麼回答。

**[使用 AI agent 安裝](#使用-ai-agent-安裝)** · [下載 DMG](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-arm64-preview.dmg) · [English](README.md)

需要 M 系列 Mac 與 macOS 27 以上。

## 安裝

### 使用 AI agent 安裝

把這段貼到 Mac 上的 **Claude Code、Codex 或 Cursor**。安裝需要含 macOS 27 SDK 的完整 Xcode。

```text
請在這台 Mac 安裝 TalkCue。使用目前開啟的原始碼資料夾，
或從 https://github.com/TseAnLin/TalkCue.git 下載 v2.5.0-preview.1。
先確認是 M 系列 Mac、macOS 27 以上，並已安裝含 macOS 27 SDK 的完整 Xcode。
閱讀 build.zsh 和 scripts/install.zsh，再執行 zsh scripts/install.zsh。
確認 TalkCue 能開啟，並告訴我裝在哪裡。
保留 macOS 安全設定，權限提示由我處理。
```

### 用 DMG 安裝

打開 DMG，把 TalkCue 拖進「應用程式」後開啟。

> [!NOTE]
> 這版尚未經 Apple 公證，macOS 可能擋下首次開啟。 [Apple 開啟指引](https://support.apple.com/zh-tw/102445)

<details>
<summary>用終端機安裝</summary>

裝好 Xcode 後，解壓縮 [原始碼 ZIP](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-source.zip)，在專案資料夾執行 `zsh scripts/install.zsh`。

</details>

## 一分鐘試用

輸入語言選英文，在 TalkCue 下方貼上 **What is the goal of the pilot?**，就會看到內建題庫的答案。

<details>
<summary>用範例文件試回覆建議</summary>

從「參考資料 → 加入文件…」匯入一份範例，再貼上問題。

- [Orion 會議筆記](Examples/orion-meeting.md) · Who owns the Orion rollout, and what still needs approval?
- [虛構專案資料](Examples/sample-profile.txt) · How did you test the Cedar barcode scanner?

AI 擬答需啟用 Apple Intelligence。「提示詞」可調整回覆語言和風格。

</details>

## 在通話中使用

1. 選對方說的語言和字幕語言。
2. 點「選擇音源 App」，選播放通話的 App，再允許擷取音訊。
3. 想取得回覆建議，可從「參考資料」加入可選取文字的 PDF、Markdown、純文字檔或資料夾。

- **Google Meet** · 選瀏覽器。跨國週會可加專案筆記。
- **Zoom** · 選 Zoom Workplace。客戶問答可加產品 FAQ。
- **Microsoft Teams** · 選 Teams。專案交接可加交接筆記。
- **外文模擬面試** · 選播放通話的 App，再加專案經歷或自備題庫。

使用網頁版開會時，選瀏覽器。該瀏覽器其他分頁的聲音也可能被擷取。

## 語言與隱私

支援繁中、英文、日文、韓文、西班牙文和法文。介面語言可從地球圖示切換。

字幕、翻譯、文件比對和 AI 擬答都在 Mac 上處理。 [隱私與安全](SECURITY.md) · [建置與發布](RELEASING.md)
