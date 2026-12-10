# TalkCue

外語開會或練習面試時，即時看字幕和翻譯，也能用自己準備的文件或題庫取得回覆建議。

**需要 Apple Silicon（M 系列）Mac 與 macOS 27 以上。**

[下載預覽版 DMG](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-arm64-preview.dmg) · [English](README.md)

## 安裝

### 下載 DMG

1. 打開 DMG，把 **TalkCue** 拖進「應用程式」。
2. 從「應用程式」開啟 **TalkCue**。

> **預覽版尚未經 Apple 公證。** macOS 可能會擋下第一次開啟。確認信任下載來源後，先嘗試開啟一次，再到「系統設定 → 隱私權與安全性」點「強制打開」。如果沒有這個選項，可以改用原始碼安裝。 [Apple 支援](https://support.apple.com/zh-tw/102445)

### 從原始碼安裝

先安裝包含 macOS 27 SDK 的完整 Xcode。下載並解壓縮 [原始碼](https://github.com/TseAnLin/TalkCue/releases/download/v2.5.0-preview.1/TalkCue-2.5-source.zip)，再從專案資料夾執行下方指令。

```sh
zsh scripts/install.zsh
```

腳本會將 TalkCue 裝到 `~/Applications/TalkCue.app` 並開啟。

<details>
<summary>複製給 AI agent 的安裝指令</summary>

```text
請在這台 Mac 安裝 TalkCue。使用已開啟的原始碼資料夾，
或下載 https://github.com/TseAnLin/TalkCue.git 的 v2.5.0-preview.1。
先確認是 Apple Silicon、macOS 27 以上，且有含 macOS 27 SDK 的完整 Xcode。
查看 build.zsh 和 scripts/install.zsh，再執行 zsh scripts/install.zsh。
確認 App 能開啟，並告訴我安裝位置。保留 macOS 安全設定，權限提示由我操作。
```

</details>

## 一分鐘試用

輸入語言選英文，在畫面下方貼上問題。

| 想試什麼 | 貼上這個問題 |
| --- | --- |
| **內建題庫** | What is the goal of the pilot? |
| **跨國會議** · 加入 [Orion 會議筆記](Examples/orion-meeting.md) | Who owns the Orion rollout, and what still needs approval? |
| **外文面試** · 加入 [虛構專案資料](Examples/sample-profile.txt) | How did you test the Cedar barcode scanner? |

從「參考資料 → 加入文件…」匯入範例。開啟 Apple Intelligence 即可試用 AI 擬答。

## 應用場景

| 情境 | 音源選哪個 | 可以準備什麼 |
| --- | --- | --- |
| **Google Meet** · 跨國團隊週會 | 開著 Meet 的瀏覽器，例如 Chrome | 專案筆記，方便查誰負責哪件事、什麼時候要完成。 |
| **Zoom** · 客戶簡報與問答 | Zoom Workplace，網頁版則選瀏覽器 | 產品 FAQ，客戶問到功能或價格時可以快速參考。 |
| **Microsoft Teams** · 跨部門交接 | Microsoft Teams，網頁版則選瀏覽器 | 交接文件，隨時確認待辦和下一步。 |
| **外文模擬面試** · 用 Meet 或 Zoom 練習 | 播放通話的 App | 專案經歷或自備題庫，遇到追問時可參考回覆建議。 |

## 在通話中使用

1. 選對方說的語言和字幕語言。
2. 按「選擇音源 App」，選播放通話的 App，並允許 macOS 擷取音訊。
3. 從「參考資料」加入可選取文字的 PDF、Markdown、純文字檔或資料夾。用「提示詞」調整回覆的語言、長度或風格。

右上角地球圖示可切換介面語言。支援繁中、英文、日文、韓文、西班牙文和法文，首次使用某語言時可能需要下載語言資源。選瀏覽器當音源時，也可能收到其他分頁的聲音。

## 隱私

字幕、翻譯、文件比對和 AI 回覆都在 Mac 上處理。回覆顯示在畫面上供你參考，文件路徑與提示詞會存在本機設定。請在允許使用即時輔助的通話中使用。

[隱私與安全](SECURITY.md) · [建置與發布說明](RELEASING.md)
