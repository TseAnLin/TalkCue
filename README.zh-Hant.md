# TalkCue
[English](README.md) · [測試範例](Examples/)

外語會議中，左側看即時字幕，右側看根據自己準備的資料擬出的回覆。也能用同一套流程練習外文面試。回答只顯示在你的 Mac，由你決定怎麼說。

**支援 M 系列 Mac、macOS 27 以上。** 介面、語音與字幕可選繁中、英文、日文、韓文、西班牙文和法文。AI 擬答需有可用的 Apple Intelligence。第一次使用某個語言時，macOS 可能需要下載模型。即使 AI 沒就緒，仍可輸入問題測試題庫。

## 兩種安裝方式

**下載 DMG。** 到 [TalkCue 2.5 預覽版下載頁](https://github.com/TseAnLin/TalkCue/releases/tag/v2.5.0-preview.1)，展開 **Assets**，下載 `TalkCue-2.5-arm64-preview.dmg`。打開後把 TalkCue 拖到「應用程式」。這版使用本機簽章，尚未經 Apple 公證。如果 macOS 擋下，請保留安全設定，改用下方的原始碼安裝方式。

**交給 AI agent 安裝。** 把下面這段貼給能操作這台 Mac 終端機的工具，例如 Codex、Claude Code 或 Cursor。這種方式需要完整 Xcode 和相容的 macOS 27 SDK。

```text
請在這台 Mac 安裝 TalkCue。從 https://github.com/TseAnLin/TalkCue.git 下載 tag v2.5.0-preview.1 到新資料夾，或使用我已開啟的 TalkCue 原始碼資料夾。保留現有修改。
先確認這台是 Apple Silicon、macOS 27 以上，並已安裝有相容 SDK 的完整 Xcode。缺少條件或需要我接受 Apple 授權時，請停下來告訴我。
先讀 build.zsh 和 scripts/install.zsh，再從專案根目錄執行 zsh scripts/install.zsh。
確認指令成功，並執行 codesign --verify --strict "$HOME/Applications/TalkCue.app"。確認 App 已開啟，告訴我安裝位置。
不要用 sudo、修改 Gatekeeper、移除隔離標記、代為授予音訊權限，或上傳我的檔案。
```

## 一分鐘測試，不用開會

保留英文輸入，在下方文字欄貼上問題。範例資料都是虛構的，可從 DMG 的 **Examples** 資料夾或上方「測試範例」取得。

| 情境 | 操作 | 預期看到 |
|---|---|---|
| 題庫 | 直接問 **What is the goal of the pilot?** | 題庫原答提到先測試預約表單是否好用。 |
| 跨國會議 | 從「參考資料 → 加入文件…」選 [orion-meeting.md](Examples/orion-meeting.md)，問 **Who owns the Orion rollout, and what still needs approval?** | Maya 負責，仍待財務核准。 |
| 外文面試 | 加入 [sample-profile.txt](Examples/sample-profile.txt)，問 **How did you test the Cedar barcode scanner?** | 回覆應提到用裝箱單核對掃描結果。 |

要聽實際對話時，選對方說的語言、字幕語言，再按「選擇音源 App」。選 Chrome 等瀏覽器時，其他分頁播放的聲音也可能被聽到。右上角地球圖示可單獨更換介面語言。

## 自己的資料怎麼用

支援有文字層的 PDF、Markdown、UTF-8 純文字，以及多個資料夾。建議只選這場會議會用的文件。「提示詞」可指定回覆長度和語言。信心分數反映資料與問題的吻合程度，重要的數字、承諾和個人經歷請自行核對。

音訊、文件比對與 AI 擬答都在本機處理。App 會記住來源路徑、自訂提示詞與設定。停止聆聽後，畫面仍保留最近字幕和回答，關閉 App 即可清除畫面。實際會議或面試中使用時，請先確認參與者同意及主辦方規定。
