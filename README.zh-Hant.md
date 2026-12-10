# TalkCue

在 Mac 上看外語通話的即時字幕和翻譯。加入筆記或題庫，就能在被問到時參考回覆建議。

**[使用 AI agent 安裝](#使用-ai-agent-安裝)** · [下載 macOS 預覽版（DMG）](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-arm64-preview.dmg) · [English](README.md)

適用於搭載 M 系列晶片、執行 macOS 27 以上的 Mac。

## 安裝

### 使用 AI agent 安裝

把下方指令貼到這台 Mac 上的 Claude Code、Codex 或 Cursor，就能請它下載並安裝 TalkCue。從原始碼安裝需要含 macOS 27 SDK 的完整 Xcode。

```text
請在這台 Mac 安裝 TalkCue。使用目前開啟的原始碼資料夾，
或 clone https://github.com/TseAnLin/TalkCue.git 的 v2.5.0-preview.1。
確認是 Apple Silicon、macOS 27 以上，且已安裝含 macOS 27 SDK 的完整 Xcode。
先閱讀 build.zsh 和 scripts/install.zsh，再執行 zsh scripts/install.zsh。
確認 App 能開啟，並告訴我安裝位置。保留現有的 macOS 安全設定，權限提示由我處理。
```

### 下載 DMG 安裝

打開 DMG，把 **TalkCue** 拖進「應用程式」，再從那裡開啟。

> [!NOTE]
> **這版尚未經 Apple 公證。** 如果 macOS 擋下首次開啟，請先確認下載來源，再依 Apple 的指引操作。 [Apple 開啟指引](https://support.apple.com/zh-tw/102445)

<details>
<summary>用終端機自行安裝</summary>

先安裝含 macOS 27 SDK 的完整 Xcode，再解壓縮 [原始碼 ZIP](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-source.zip)。在專案資料夾執行 `zsh scripts/install.zsh`，腳本會安裝並開啟 `~/Applications/TalkCue.app`。

</details>

## 在通話中使用

1. **選語言。** 設定對方說的語言和你想看的字幕語言。
2. **選音源。** 按「選擇音源 App」，選正在播放通話的 App，並允許 macOS 擷取音訊。
3. **加資料。** 從「參考資料」加入 PDF、Markdown、純文字檔或資料夾。PDF 需要可選取的文字。

**音源怎麼選**

- 在 **Google Meet** 開跨國週會時，選開著 Meet 的瀏覽器。加專案筆記，方便查負責人或期限。
- 用 **Zoom** 做客戶問答時，選 Zoom Workplace。加產品 FAQ，方便回應功能或價格問題。
- 在 **Microsoft Teams** 交接專案時，選 Teams。加交接筆記，方便確認待辦和下一步。
- 練習 **外文模擬面試** 時，選播放通話的 App。加專案經歷或自備題庫，練習回答追問。

Zoom 和 Teams 的網頁版也選瀏覽器。TalkCue 可能同時聽到該瀏覽器其他分頁的聲音。

## 一分鐘試用

輸入語言選英文，在 App 下方貼上 **What is the goal of the pilot?**。內建題庫會顯示對應答案。

<details>
<summary>用範例文件試試回覆建議</summary>

用「參考資料 → 加入文件…」匯入其中一份範例，再貼上問題。

- 加入 [Orion 會議筆記](Examples/orion-meeting.md)，問 **Who owns the Orion rollout, and what still needs approval?**
- 加入 [虛構專案資料](Examples/sample-profile.txt)，問 **How did you test the Cedar barcode scanner?**

AI 擬答需要啟用 Apple Intelligence。可用「提示詞」調整回覆語言、長度和風格。

</details>

## 語言與隱私

- 支援繁中、英文、日文、韓文、西班牙文和法文。右上角地球圖示可切換介面語言。第一次使用某個語言時，macOS 可能會下載語言資源。
- 字幕、翻譯、文件比對和 AI 擬答都在 Mac 上處理。建議回覆只顯示在 TalkCue。請在允許使用即時輔助的通話中使用。

[隱私與安全](SECURITY.md) · [建置與發布](RELEASING.md)
