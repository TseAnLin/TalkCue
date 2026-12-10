import AppKit
import SwiftUI
import Translation

final class InterviewCueDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct InterviewCueApp: App {
    @NSApplicationDelegateAdaptor(InterviewCueDelegate.self) private var delegate
    @StateObject private var session = InterviewSession()

    var body: some Scene {
        Window("TalkCue", id: "interview-cue") {
            CueWindow(session: session, captions: session.captions)
                .frame(minWidth: 410, minHeight: 530)
                .preferredColorScheme(.light)
        }
        .defaultSize(width: 980, height: 680)
        .windowLevel(.normal)
    }
}

struct CueWindow: View {
    @ObservedObject var session: InterviewSession
    @ObservedObject var captions: LiveCaptions
    @StateObject private var promptEditor = ReplyPromptEditorState()
    @AppStorage(InterfaceCopy.preference) private var languageChoice = InterfaceCopy.system
    private var ui: InterfaceCopy { InterfaceCopy(languageChoice) }
    private let accent = FoldColor.violet
    @AppStorage("captionPaneFraction") private var savedSplit = 0.5
    @StateObject private var dividerDrag = PaneDragState()
    private let surface = Color.white

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { geometry in
                if geometry.size.width >= 740 {
                    splitPanels(width: geometry.size.width)
                } else {
                    VStack(spacing: 0) {
                        captionPanel.frame(height: geometry.size.height * 0.43)
                        Divider()
                        questionPanel
                    }
                }
            }
            if session.state == .idle { textInput }
            footer
        }
        .environment(\.locale, ui.locale)
        .background(FoldColor.paper)
        .foregroundStyle(FoldColor.ink)
        .tint(accent)
        .sheet(isPresented: Binding(
            get: { session.state == .picking },
            set: { if !$0 { session.cancelSourceSelection() } }
        )) { sourcePicker }
        .translationTask(captions.configuration) { translator in
            await captions.translate(using: translator)
        }
        .background {
            Color.clear.allowsHitTesting(false).translationTask(session.pivotConfig) { translator in
                await session.translateQuestions(using: translator)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            FoldMark().padding(3).frame(width: 35, height: 35)
                .background(FoldColor.plum, in: RoundedRectangle(cornerRadius: 9))
            Text("TalkCue")
                .font(.system(size: 27, weight: .medium, design: .serif))
                .tracking(-1.0)
            Spacer(minLength: 6)
            interfaceMenu
            contextMenu
        }
        .padding(.horizontal, 20).padding(.vertical, 13)
        .overlay(alignment: .bottom) { Divider() }
    }

    private var interfaceMenu: some View {
        Menu {
            Picker(ui("介面語言"), selection: $languageChoice) {
                Text(ui("跟隨系統")).tag(InterfaceCopy.system)
                Divider()
                ForEach(CaptionLanguage.allCases, id: \.self) { language in
                    Text(verbatim: language == .traditionalChinese ? "繁體中文" : language.label).tag(language.rawValue)
                }
            }.pickerStyle(.inline)
        } label: {
            Image(systemName: "globe")
        }
        .fixedSize()
        .accessibilityLabel(ui("介面語言"))
        .help(ui("介面語言"))
    }

    private var captionPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(ui("即時翻譯")).font(.system(size: 21, weight: .bold))
                Spacer()
                Menu {
                    Menu(ui("對方說的語言")) {
                        ForEach(CaptionLanguage.allCases, id: \.self) { language in
                            Button { session.setSpoken(language) } label: {
                                if language == session.spoken { Label(language.label, systemImage: "checkmark") } else { Text(language.label) }
                            }
                        }
                    }.disabled(session.state != .idle)
                    Divider()
                    Text(ui("字幕翻譯"))
                    ForEach(CaptionLanguage.allCases, id: \.self) { language in
                        Button { captions.setTarget(language) } label: {
                            if language == captions.target { Label(language.label, systemImage: "checkmark") } else { Text(language.label) }
                        }
                    }
                } label: {
                    Text(session.spoken.shortLabel + " → " + captions.target.shortLabel).font(.caption.weight(.semibold))
                }.fixedSize().help(ui("選擇對方說的語言和字幕翻譯"))
            }
            if captions.lines.isEmpty && captions.draft.isEmpty {
                emptyTranscript
            } else {
                transcript
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var emptyTranscript: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "captions.bubble")
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(FoldColor.muted)
                .padding(8)
                .background(FoldColor.ink.opacity(0.035), in: RoundedRectangle(cornerRadius: 9))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(ui(session.state == .listening ? "等待語音" : (session.state == .preparing ? "準備聆聽" : "等待音源")))
                    .font(.headline)
                Text(ui(session.state == .listening ? "原文和翻譯會顯示在這裡。" : "選擇播放對話的 App，即可開始聆聽。"))
                    .font(.callout).foregroundStyle(FoldColor.muted)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(FoldColor.line.opacity(0.6)) }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func splitPanels(width: CGFloat) -> some View {
        let available = width - PaneSplit.handle
        let left = PaneSplit.width(for: dividerDrag.width ?? available * savedSplit, available: available)
        return HStack(spacing: 0) {
            captionPanel.frame(width: left)
            ZStack {
                Rectangle().fill(FoldColor.line).frame(width: 1)
                Capsule().fill(dividerDrag.width != nil ? accent : FoldColor.muted.opacity(0.5))
                    .frame(width: 3, height: 27)
            }
            .frame(width: PaneSplit.handle)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .overlay {
                DividerMouseArea(width: left, change: { dividerDrag.width = $0 }, commit: { proposed in
                    savedSplit = PaneSplit.width(for: proposed, available: available) / available
                    dividerDrag.width = nil
                }, reset: { dividerDrag.width = nil; savedSplit = 0.5 })
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ui("調整欄寬"))
            .accessibilityValue(Text(Double(left / available).formatted(.percent.precision(.fractionLength(0)))))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: savedSplit = PaneSplit.width(for: left + 32, available: available) / available
                case .decrement: savedSplit = PaneSplit.width(for: left - 32, available: available) / available
                @unknown default: break
                }
            }
            .help(ui("拖曳調整欄寬，按兩下恢復對半。"))
            questionPanel.frame(width: available - left)
        }
        .onDisappear { dividerDrag.width = nil }
    }

    private var transcript: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(captions.lines) { line in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(line.time, style: .time)
                                .font(.system(size: 11, design: .monospaced)).foregroundStyle(FoldColor.muted)
                            Text(line.original).font(.system(size: 16)).lineSpacing(3)
                            if let chinese = line.translation {
                                Text(chinese).font(.system(size: 19, weight: .medium))
                                    .lineSpacing(4).foregroundStyle(FoldColor.violet)
                            } else if session.spoken != captions.target {
                                Text(ui(captions.state == .failed ? "翻譯待重試" : "翻譯中…"))
                                    .font(.caption).foregroundStyle(FoldColor.muted)
                            }
                        }
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        Divider().padding(.horizontal, 16)
                    }
                    if !captions.draft.isEmpty {
                        Label(ui("辨識中"), systemImage: "waveform").font(.caption.bold())
                            .foregroundStyle(FoldColor.violet).padding(.horizontal, 16).padding(.top, 12)
                        Text(captions.draft).font(.system(size: 16)).padding(16)
                    }
                    Color.clear.frame(height: 1).id("latest-caption")
                }
            }
            .background(.white, in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(FoldColor.line).allowsHitTesting(false) }
            .onChange(of: captions.lines.last?.id) { _, _ in scroll.scrollTo("latest-caption", anchor: .bottom) }
            .onChange(of: captions.lines.last?.translation) { _, _ in scroll.scrollTo("latest-caption", anchor: .bottom) }
            .onChange(of: captions.draft) { _, _ in scroll.scrollTo("latest-caption", anchor: .bottom) }
        }
    }

    private var textInput: some View {
        HStack(spacing: 10) {
            Image(systemName: "text.cursor").foregroundStyle(FoldColor.muted)
            TextField(ui("輸入內容或問題"), text: $session.testQuestion)
                .textFieldStyle(.plain).onSubmit(runTest)
            Button(action: runTest) {
                Image(systemName: "arrow.up.circle.fill").font(.title2)
            }
            .buttonStyle(.plain)
            .foregroundStyle(session.testQuestion.isEmpty ? FoldColor.muted.opacity(0.6) : accent)
            .disabled(session.testQuestion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel(ui("送出"))
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.white, in: RoundedRectangle(cornerRadius: 9))
        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(FoldColor.line).allowsHitTesting(false) }
        .padding(.horizontal, 18).padding(.bottom, 12)
    }

    private func runTest() {
        session.test(session.testQuestion)
        session.testQuestion = ""
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if session.status == "音源中斷" || session.state == .preparing {
                Text(ui(session.message)).font(.caption).textSelection(.enabled)
            }
            HStack(spacing: 9) {
                Circle()
                    .fill(session.state == .listening ? Color(red: 0.12, green: 0.53, blue: 0.34) : FoldColor.muted)
                    .frame(width: 7, height: 7)
                Text(session.sourceName.map { "\(ui(session.status)) · \($0)" } ?? ui(session.status))
                    .font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Divider().frame(height: 14)
                translationControl
                if session.pivotError { Button(ui("重試問句翻譯"), action: session.configurePivot).buttonStyle(.link) }
                Spacer(minLength: 0)
                if session.state == .listening {
                    Button { Task { await session.stop() } } label: { Label(ui("停止"), systemImage: "stop.fill") }
                        .buttonStyle(FoldButtonStyle())
                } else {
                    Button(action: session.chooseSource) { Label(ui("選擇音源 App"), systemImage: "speaker.wave.2") }
                        .buttonStyle(FoldButtonStyle(primary: true))
                        .disabled(session.state != .idle)
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .background(.white)
        .overlay(alignment: .top) { Divider() }
    }

    @ViewBuilder private var translationControl: some View {
        switch captions.state {
        case .idle: Button(ui("準備翻譯"), action: captions.prepare).buttonStyle(.link)
        case .preparing: Text(ui("準備翻譯中")).font(.caption)
        case .ready: Text(ui("翻譯就緒")).font(.caption).foregroundStyle(FoldColor.muted)
        case .failed: Button(ui("重試翻譯"), action: captions.prepare).buttonStyle(.link)
        }
    }

    private var sourcePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(ui("選擇音源 App")).font(.title2.bold())
                    Text(ui("只聆聽你選的 App。")).font(.callout).foregroundStyle(FoldColor.muted)
                }
                Spacer()
                Button(ui("取消"), action: session.cancelSourceSelection).keyboardShortcut(.cancelAction)
            }
            Divider()
            if session.audioSources.isEmpty {
                Text(ui("請先開啟要聆聽的 App，再重新選擇音源。")).padding(.vertical, 18)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(session.audioSources) { source in
                            Button {
                                Task { await session.start(using: source) }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: source.bundleURL.path))
                                        .resizable().frame(width: 26, height: 26)
                                    Text(source.name).font(.body.weight(.medium))
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(FoldColor.muted)
                                }
                                .padding(9).background(.white, in: RoundedRectangle(cornerRadius: 7))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: min(CGFloat(session.audioSources.count) * 48, 320))
            }
        }
        .padding(22).frame(width: 360)
        .background(FoldColor.paper).foregroundStyle(FoldColor.ink)
    }
    private var questionPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(ui("回覆建議")).font(.system(size: 21, weight: .bold))
                Spacer()
                Menu {
                    Toggle(ui("使用題庫"), isOn: Binding(get: { session.bankEnabled }, set: session.setBankEnabled))
                    Button(ui("選擇問答 Markdown 檔…"), action: session.chooseBankFile)
                    Button(ui("恢復原本題庫"), action: session.restoreBank)
                } label: { Text(session.bankLoading ? ui("題庫載入中") : (session.bankEnabled ? ui.format("題庫 · %d", session.count) : ui("題庫關閉"))).font(.caption) }.fixedSize()
                .alert(ui("無法開啟問答檔"), isPresented: Binding(get: { session.bankNotice != nil }, set: { if !$0 { session.bankNotice = nil } })) {
                    Button(ui("好")) { session.bankNotice = nil }
                } message: { Text(ui(session.bankNotice ?? "")) }
                Button {
                    promptEditor.text = session.replyPrompt
                    promptEditor.isPresented = true
                } label: { Label(ui("提示詞"), systemImage: "slider.horizontal.3") }
                .help(ui("自訂 AI 回覆提示詞"))
                .sheet(isPresented: $promptEditor.isPresented) {
                    ReplyPromptEditor(editor: promptEditor, ui: ui, save: session.saveReplyPrompt)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 15)
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Color.clear.frame(height: 1).id("qa-top")
                        if !session.lastQuestion.isEmpty {
                            Text(session.lastQuestion).font(.subheadline.weight(.semibold)).foregroundStyle(FoldColor.ink)
                                .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if !session.isCheckingBank && (!session.draftAnswer.isEmpty || !session.draftStatus.isEmpty) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(ui(session.answerConfidence?.basis.hasPrefix("文件原文") == true ? "參考摘錄" : (session.selected == nil ? "AI 回覆" : "針對這題的說法"))).font(.caption.bold()).foregroundStyle(accent)
                                    Spacer()
                                    if let confidence = session.answerConfidence { badge(confidence) }
                                }
                                if session.draftAnswer.isEmpty {
                                    Text(ui(session.draftStatus)).font(.callout).foregroundStyle(FoldColor.muted)
                                } else {
                                    Text(session.draftAnswer)
                                        .font(.system(size: 16))
                                        .lineSpacing(4)
                                        .textSelection(.enabled)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(surface, in: RoundedRectangle(cornerRadius: 10))
                        }
                        if let question = session.selected {
                            if session.draftAnswer.isEmpty { answerCard(question) }
                            else {
                                if !question.keywords.isEmpty { Text(question.keywords.joined(separator: " · ")).font(.caption.weight(.medium)).foregroundStyle(accent) }
                                DisclosureGroup(ui("查看題庫原答")) { answerCard(question) }.font(.callout)
                            }
                        }
                        if !session.candidates.isEmpty {
                            Text(ui("選擇相近的題目")).font(.callout).foregroundStyle(FoldColor.muted)
                            ForEach(session.candidates) { candidate in
                                Button {
                                    session.choose(candidate)
                                } label: {
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        Text(candidate.id).monospaced().foregroundStyle(accent)
                                        Text(candidate.question.prompt)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                        badge(.bank(1 - candidate.distance, basis: "相近題"))
                                    }
                                    .padding(12)
                                    .background(surface, in: RoundedRectangle(cornerRadius: 10))
                                }
                                .buttonStyle(.plain)
                            }
                        } else if !session.isCheckingBank && session.selected == nil && session.draftAnswer.isEmpty && session.draftStatus.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Image(systemName: "quote.bubble").font(.title2).foregroundStyle(accent)
                                Text(ui("等待問題")).font(.headline)
                                Text(ui("收到問題後，這裡會顯示題庫回答或 AI 回覆。"))
                                    .font(.callout).foregroundStyle(FoldColor.muted)
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 12)
                }
                .onChange(of: session.selected?.id) { _, _ in
                    scroll.scrollTo("qa-top", anchor: .top)
                }
                .onChange(of: session.lastQuestion) { _, _ in
                    scroll.scrollTo("qa-top", anchor: .top)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(FoldColor.lilac.opacity(0.10))
    }

    private func badge(_ confidence: ReplyConfidence) -> some View {
        Text(ui.confidence(confidence))
            .font(.system(size: 11, weight: .semibold)).monospacedDigit()
            .foregroundStyle(confidence.points < 50 ? Color(red: 0.51, green: 0.27, blue: 0.05) : FoldColor.violet)
            .padding(.horizontal, 7).padding(.vertical, 4)
            .background((confidence.points < 50 ? Color.orange : FoldColor.lilac).opacity(0.16), in: Capsule())
            .help(ui("分數反映問法和資料的吻合程度，沒有做過正確率校準。"))
    }

    private func folderLabel(_ folder: URL) -> String {
        let sameName = session.contextFolders.filter { $0.lastPathComponent == folder.lastPathComponent }
        return sameName.count > 1 ? folder.path : folder.lastPathComponent
    }

    private var contextMenu: some View {
        Menu {
            if !session.contextFolders.isEmpty {
                Text(ui.format("來源數 · %d", session.contextFolders.count) + " · " + session.contextStatus.label(ui))
                ForEach(session.contextFolders, id: \.self) { folder in Text(folderLabel(folder)) }
                Divider()
            }
            Button(ui("加入文件…"), action: session.chooseContextFiles)
            Button(ui("加入參考資料夾…"), action: session.chooseContextFolders)
            if !session.contextFolders.isEmpty {
                Button(ui("重新掃描參考資料"), action: session.reloadContextFolders)
                Menu(ui("移除參考來源")) {
                    ForEach(session.contextFolders, id: \.self) { folder in
                        Button(folderLabel(folder)) { session.removeContextFolder(folder) }
                    }
                }
            }
        } label: {
            Label(ui("參考資料"), systemImage: session.contextFolders.isEmpty ? "folder" : "folder.fill")
                .font(.callout.weight(.medium))
        }
        .fixedSize()
        .accessibilityLabel(ui("參考資料"))
        .help(session.contextFolders.isEmpty ? ui("加入 AI 回覆使用的文件") : session.contextStatus.label(ui))
    }

    private func answerCard(_ question: InterviewQuestion) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(question.id).font(.caption.monospaced().weight(.bold)).foregroundStyle(accent)
                    Spacer()
                    if let confidence = session.bankConfidence { badge(confidence) }
                }
                Text(question.prompt)
                    .font(.title2.weight(.semibold))
                    .textSelection(.enabled)
            }
            if !question.keywords.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                Text(ui("回答關鍵字")).font(.caption.weight(.semibold))
                ForEach(question.keywords, id: \.self) { keyword in
                    Text(keyword)
                        .font(.callout.weight(.medium))
                        .textSelection(.enabled)
                }
            }
            .foregroundStyle(accent)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
            }
            VStack(alignment: .leading, spacing: 7) {
                Text(ui("參考回答"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(FoldColor.muted)
                Text(question.answer)
                    .font(.system(size: 16))
                    .lineSpacing(5)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(surface, in: RoundedRectangle(cornerRadius: 14))
    }

}

@MainActor
private final class ReplyPromptEditorState: ObservableObject {
    @Published var text = ""
    @Published var isPresented = false
}

private struct ReplyPromptEditor: View {
    @ObservedObject var editor: ReplyPromptEditorState
    let ui: InterfaceCopy
    let save: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(ui("AI 回覆提示詞")).font(.title2.bold())
            Text(ui("適用於 AI 新擬或調整的回答。可以指定回覆語言、長度和格式。"))
                .font(.callout).foregroundStyle(FoldColor.muted)
            TextEditor(text: $editor.text)
                .font(.body).accessibilityLabel(ui("提示詞內容"))
                .frame(minHeight: 140).padding(6)
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(FoldColor.line) }
            HStack {
                Button(ui("恢復預設")) { editor.text = InterviewAnswerer.defaultPrompt }
                Spacer()
                Button(ui("取消")) { editor.isPresented = false }.keyboardShortcut(.cancelAction)
                Button(ui("儲存")) {
                    save(editor.text)
                    editor.isPresented = false
                }
                .keyboardShortcut(.defaultAction)
                .disabled(editor.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20).frame(width: 400).background(FoldColor.paper)
    }

}

@main
struct EntryPoint {
    @MainActor
    static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if arguments.first == "--match" {
            do {
                let bank = try QuestionBank()
                let matcher = QuestionMatcher(questions: bank.questions)
                for text in arguments.dropFirst() {
                    let result = matcher.selection(text)
                    print("\(text) → \(result.automatic?.id ?? result.candidates.map(\.id).joined(separator: ", "))")
                }
            } catch {
                print(error.localizedDescription)
                exit(1)
            }
        } else {
            InterviewCueApp.main()
        }
    }
}
