import AppKit
import AVFoundation
import Combine
import Foundation
import Speech
import Translation
import UniformTypeIdentifiers

final class AudioOutput {
    private let converter: AnalyzerInputConverter
    private let continuation: AsyncStream<AnalyzerInput>.Continuation
    private let onError: (Error) -> Void

    init(converter: AnalyzerInputConverter, continuation: AsyncStream<AnalyzerInput>.Continuation,
         onError: @escaping (Error) -> Void) {
        self.converter = converter
        self.continuation = continuation
        self.onError = onError
    }

    func receive(_ pcm: AVAudioPCMBuffer) {
        do {
            for input in try converter.convert(pcm, at: nil) {
                continuation.yield(input)
            }
        } catch {
            continuation.finish()
            onError(error)
        }
    }
}

struct CueError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

@MainActor
final class InterviewSession: NSObject, ObservableObject {
    enum State {
        case idle, picking, preparing, listening, stopping
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var status = "已停止"
    @Published private(set) var sourceName: String?
    @Published private(set) var audioSources: [AppAudioSource] = []
    @Published private(set) var message = "選擇要聆聽的 App。"
    @Published private(set) var selected: InterviewQuestion?
    @Published private(set) var candidates: [QuestionMatch] = []
    @Published private(set) var lastQuestion = ""
    @Published private(set) var count = 0
    @Published private(set) var bankEnabled = !UserDefaults.standard.bool(forKey: "bankDisabled")
    @Published var bankNotice: String?
    private var bankURL: URL {
        UserDefaults.standard.string(forKey: "selectedQuestionBank").map { URL(fileURLWithPath: $0) } ?? QuestionBank.defaultURL
    }
    func chooseBankFile() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.init(filenameExtension: "md") ?? .plainText, .init(filenameExtension: "markdown") ?? .plainText]
        picker.prompt = InterfaceCopy.current("使用問答檔")
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            _ = try QuestionBank(url: url)
            UserDefaults.standard.set(url.path, forKey: "selectedQuestionBank")
            setBankEnabled(true)
        } catch { bankNotice = error.localizedDescription }
    }
    func restoreBank() {
        UserDefaults.standard.removeObject(forKey: "selectedQuestionBank")
        setBankEnabled(true)
    }
    func setBankEnabled(_ enabled: Bool) {
        bankEnabled = enabled
        UserDefaults.standard.set(!enabled, forKey: "bankDisabled")
        resetDraft(); isCheckingBank = false; candidates = []; selected = nil; bankConfidence = nil
        readQuestionBank()
    }

    @Published private(set) var draftAnswer = ""
    @Published private(set) var draftStatus = ""
    @Published private(set) var isCheckingBank = false
    @Published private(set) var contextFolders: [URL] = []
    @Published private(set) var contextStatus: ReferenceStatus = .empty
    @Published private(set) var replyPrompt = UserDefaults.standard.string(forKey: "replyPrompt") ?? InterviewAnswerer.defaultPrompt
    @Published var testQuestion = ""

    let captions = LiveCaptions()
    private lazy var answerer = InterviewAnswerer()
    private var questionBank: QuestionBankSearch?
    @Published private(set) var bankLoading = false
    private var bankLoad: Task<QuestionBankSearch?, Never>?
    private var bankRevision = UUID()
    private var draftTask: Task<Void, Never>?
    private static let foldersKey = "referenceFolders"
    private var context: InterviewContext?
    private var contextLoad: Task<InterviewContext, Error>?
    private var contextLoadID = UUID()
    private let queue = DispatchQueue(label: "local.interview-cue.audio")
    private var capture: AppAudioCapture?
    private var speech: SpeechAnalyzer?
    private var continuation: AsyncStream<AnalyzerInput>.Continuation?
    private var results: Task<Void, Never>?
    private var pendingTask: Task<Void, Never>?
    private var pendingQuestion = ""
    private var lastFinal = ""
    private var memory = ConversationMemory()
    @Published private(set) var answerConfidence: ReplyConfidence?
    @Published private(set) var bankConfidence: ReplyConfidence?



    override init() {
        super.init()
        configurePivot()
        readQuestionBank()
        let defaults = UserDefaults.standard
        if let paths = defaults.stringArray(forKey: Self.foldersKey) {
            contextFolders = paths.map { URL(fileURLWithPath: $0) }
        } else if let path = defaults.string(forKey: "interviewContextFolder") {
            contextFolders = [URL(fileURLWithPath: path, isDirectory: true)]
            defaults.set([path], forKey: Self.foldersKey)
        }
        reloadContextFolders()
    }

    private func readQuestionBank() {
        bankLoad?.cancel()
        let id = UUID()
        bankRevision = id
        guard bankEnabled else { bankLoad = nil; bankLoading = false; questionBank = nil; count = 0; return }
        let url = bankURL
        bankLoading = true
        let old = questionBank
        let task = Task.detached(priority: .userInitiated) { () -> QuestionBankSearch? in
            guard let bank = try? QuestionBank(url: url), !Task.isCancelled else { return nil }
            if let old, old.questions == bank.questions { return old }
            return QuestionBankSearch(questions: bank.questions)
        }
        bankLoad = task
        Task {
            let found = await task.value
            guard bankRevision == id else { return }
            bankLoad = nil; bankLoading = false; questionBank = found
            count = found?.questions.filter { !$0.id.contains(".") }.count ?? 0
        }
    }

    func saveReplyPrompt(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        replyPrompt = trimmed.isEmpty ? InterviewAnswerer.defaultPrompt : trimmed
        UserDefaults.standard.set(replyPrompt, forKey: "replyPrompt")
        answerer.resetPreparation()
        if state == .listening { answerer.prepare(prompt: replyPrompt) }
    }

    func chooseContextFiles() {
        let panel = NSOpenPanel()
        panel.prompt = InterfaceCopy.current("加入文件")
        panel.allowedContentTypes = [.pdf, .plainText] + ["md","markdown"].compactMap { .init(filenameExtension: $0) }
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            Task { @MainActor in self?.addContextFolders(panel.urls) }
        }
    }
    func chooseContextFolders() {
        let panel = NSOpenPanel()
        panel.prompt = InterfaceCopy.current("加入")
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.directoryURL = contextFolders.last?.deletingLastPathComponent()
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            Task { @MainActor in self?.addContextFolders(panel.urls) }
        }
    }

    func addContextFolders(_ folders: [URL]) {
        var next = contextFolders
        var paths = Set(next.map { $0.standardizedFileURL.resolvingSymlinksInPath().path })
        for folder in folders.map({ $0.standardizedFileURL.resolvingSymlinksInPath() }) where paths.insert(folder.path).inserted {
            next.append(folder)
        }
        setContextFolders(next)
    }

    func removeContextFolder(_ folder: URL) {
        setContextFolders(contextFolders.filter { $0 != folder })
    }

    private func setContextFolders(_ folders: [URL]) {
        guard folders != contextFolders else { return }
        contextFolders = folders
        UserDefaults.standard.set(folders.map(\.path), forKey: Self.foldersKey)
        reloadContextFolders()
    }

    func reloadContextFolders() {
        contextLoad?.cancel()
        contextLoad = nil
        context = nil
        contextLoadID = UUID()
        resetDraft()
        let folders = contextFolders
        isCheckingBank = false
        guard !folders.isEmpty else { contextStatus = .empty; return }
        contextStatus = .loading
        let id = contextLoadID
        let task = Task.detached(priority: .utility) { try InterviewContext(folders: folders) }
        contextLoad = task
        Task { [weak self] in
            let result = await task.result
            guard let self, self.contextLoadID == id else { return }
            self.contextLoad = nil
            switch result {
            case .success(let library):
                self.context = library
                self.contextStatus = .ready(library.fileCount, library.unavailableFolders.map(\.lastPathComponent))
            case .failure(let error):
                self.contextStatus = error is ImportLimits.LimitError ? .tooLarge : .failed
            }
        }
    }

    func chooseSource() {
        guard state == .idle else { return }
        readQuestionBank()
        answerer.prepare(prompt: replyPrompt)
        audioSources = AppAudioSource.runningApps()
        state = .picking
        status = "選擇一個 App"
    }

    func cancelSourceSelection() {
        guard state == .picking else { return }
        state = .idle
        status = "已停止"
    }

    func stop() async {
        guard state == .listening else { return }
        await finish(status: "已停止", message: "可以再次開始，或輸入英文問題測試。")
    }

    @Published private(set) var spoken = CaptionLanguage(rawValue: UserDefaults.standard.string(forKey: "spokenLanguage") ?? "") ?? .english
    @Published private(set) var pivotConfig: TranslationSession.Configuration?
    @Published private(set) var pivotError = false
    private var pivotStream: AsyncStream<(String, UUID)>.Continuation?
    private var waiting: [(String, UUID)] = []
    private var pivotEpoch = UUID()
    private var pivotWorker = UUID()
    private var pivotSetup = UUID()

    func setSpoken(_ language: CaptionLanguage) {
        guard state == .idle, spoken != language else { return }
        spoken = language
        replyTranslator = nil
        UserDefaults.standard.set(language.rawValue, forKey: "spokenLanguage")
        cancelBankSearch(); resetDraft(); selected = nil; bankConfidence = nil; candidates = []; lastQuestion = ""
        memory.reset(); pivotEpoch = UUID()
        pivotWorker = UUID(); pivotStream?.finish(); pivotStream = nil; waiting = []; pivotError = false
        captions.setSource(language)
        configurePivot()
    }
    func configurePivot() {
        pivotError = false
        let id = UUID(); pivotSetup = id
        guard spoken != .english else { pivotConfig = nil; return }
        if var running = pivotConfig, running.source == Locale.Language(identifier: spoken.rawValue) {
            running.invalidate(); pivotConfig = running; return
        }
        let source = Locale.Language(identifier: spoken.rawValue), en = Locale.Language(identifier: "en")
        Task {
            let strategy = await LocalTranslation.strategy(from: source, to: en)
            guard pivotSetup == id else { return }
            pivotConfig = TranslationSession.Configuration(source: source, target: en, preferredStrategy: strategy)
        }
    }
    func translateQuestions(using translator: TranslationSession) async {
        let worker = UUID(); pivotWorker = worker
        let stream = AsyncStream.makeStream(of: (String, UUID).self, bufferingPolicy: .bufferingNewest(5))
        pivotStream = stream.continuation
        for item in waiting { stream.continuation.yield(item) }; waiting = []
        defer {
            stream.continuation.finish()
            if pivotWorker == worker { pivotStream = nil }
        }
        do {
            try await translator.prepareTranslation()
            for await (text, epoch) in stream.stream {
                guard !Task.isCancelled, pivotWorker == worker else { return }
                guard epoch == pivotEpoch else { continue }
                let english = try await translator.translate(text).targetText
                guard !Task.isCancelled, pivotWorker == worker, epoch == pivotEpoch else { continue }
                let isQuestion = text.contains("?") || text.contains("？") || text.contains("¿")
                match(isQuestion && !english.contains("?") ? english + "?" : english)
            }
        } catch { if !Task.isCancelled && pivotWorker == worker { pivotError = true } }
    }
    private func receiveForMatching(_ text: String) {
        if spoken == .english { match(text); return }
        if let pivotStream { pivotStream.yield((text, pivotEpoch)) }
        else { waiting.append((text, pivotEpoch)); waiting = Array(waiting.suffix(5)) }
    }
    private var replyTranslator: TranslationSession?
    private func localReply(_ text: String) async -> (text: String, translated: Bool) {
        guard spoken != .english, replyPrompt == InterviewAnswerer.defaultPrompt else { return (text,false) }
        if replyTranslator == nil {
            let lang = spoken
            let from = Locale.Language(identifier: "en"), to = Locale.Language(identifier: lang.rawValue)
            let strategy = await LocalTranslation.strategy(from: from, to: to)
            guard spoken == lang, !Task.isCancelled else { return (text,false) }
            replyTranslator = TranslationSession(installedSource: from, target: to, preferredStrategy: strategy)
        }
        if let t = replyTranslator, await t.isReady, let result = try? await t.translate(text) {
            return (result.targetText, true)
        }
        return (text,false)
    }

    func match(_ text: String) {
        guard let extracted = InterviewPrompt(transcript: text) else {
            memory.record(text, question: false)
            return
        }
        let earlier = memory.context(for: extracted.question)
        guard let prompt = InterviewPrompt(transcript: text, earlierContext: earlier) else { return }
        memory.record(extracted.text, question: true)
        match(prompt)
    }

    private func match(_ prompt: InterviewPrompt) {
        cancelBankSearch()
        resetDraft()
        lastQuestion = prompt.question
        selected = nil
        bankConfidence = nil
        candidates = []
        isCheckingBank = questionBank != nil || bankLoad != nil
        let loaded = context
        let loading = contextLoad
        // Search the bank and documents in parallel. Exact hits never wait for documents or the LLM.
        let lookup = Task { () -> [ReferenceHit] in
            let library: InterviewContext?
            if let loaded { library = loaded } else { library = try? await loading?.value }
            guard !Task.isCancelled else { return [] }
            return await library?.references(for: prompt.referenceQuery, personal: prompt.asksForPastWork) ?? []
        }
        let reload = bankLoad
        draftTask = Task { [weak self, questionBank] in
            await withTaskCancellationHandler {
                let active: QuestionBankSearch?
                if let reload { active = await reload.value } else { active = questionBank }
                guard !Task.isCancelled else { return }
                let result = await active?.selection(prompt) ?? BankDecision()
                guard let self, !Task.isCancelled else { return }
                self.isCheckingBank = false
                self.candidates = result.candidates
                if let answer = result.automatic {
                    self.selected = answer
                    self.bankConfidence = .bank(result.score, basis: result.basis)
                    self.message = "已顯示 " + answer.id
                    if !result.adapt {
                        lookup.cancel()
                        if self.spoken != .english && self.replyPrompt == InterviewAnswerer.defaultPrompt {
                            let reply = await self.localReply(answer.answer)
                            guard !Task.isCancelled else { return }
                            if reply.translated {
                                self.draftAnswer = reply.text
                                self.answerConfidence = .bank(result.score - 0.06, basis: "題庫翻譯")
                            }
                        }
                        return
                    }
                }
                if !self.answerer.isAvailable {
                    if result.automatic != nil { lookup.cancel(); return }
                    let hits = await lookup.value
                    guard !Task.isCancelled else { return }
                    if let fact = MeetingFact.owner(for: prompt, hits: hits) {
                        let r = await self.localReply(self.spoken == .english ? fact.text : fact.textForTranslation)
                        guard !Task.isCancelled else { return }
                        self.draftAnswer = r.text
                        self.answerConfidence = .init(points: fact.confidence.points - (r.translated ? 3 : 0), basis:fact.confidence.basis + (r.translated ? "・翻譯" : ""))
                    } else if let first = hits.first {
                        self.draftAnswer = first.text
                        self.answerConfidence = .init(points: min(78, 45 + Int(first.score * 35)), basis: "文件原文")
                    } else { self.draftStatus = "本機 AI 尚未就緒，也沒有找到可引用的資料。" }
                    return
                }
                self.draftStatus = "產生回覆中"
                let hits = await lookup.value
                guard !Task.isCancelled else { return }
                await self.generate(prompt, hits: hits, decision: result)
            } onCancel: { lookup.cancel() }
        }
    }

    func choose(_ choice: QuestionMatch) {
        cancelBankSearch()
        resetDraft()
        selected = choice.question
        bankConfidence = .bank(1 - choice.distance, basis: "手動選取")
        candidates = []
    }

    private func cancelBankSearch() {
        isCheckingBank = false
    }

    private func resetDraft() {
        draftTask?.cancel()
        draftTask = nil
        answerConfidence = nil
        draftAnswer = ""
        draftStatus = ""
    }

    private func generate(_ prompt: InterviewPrompt, hits: [ReferenceHit], decision: BankDecision) async {
        let bank = decision.automatic
        if bank == nil && replyPrompt == InterviewAnswerer.defaultPrompt, let fact = MeetingFact.owner(for: prompt, hits: hits) {
            let reply = await localReply(spoken == .english ? fact.text : fact.textForTranslation)
            guard !Task.isCancelled else { return }
            draftAnswer = reply.text
            answerConfidence = .init(points: fact.confidence.points - (reply.translated ? 3 : 0),
                                     basis: fact.confidence.basis + (reply.translated ? "・翻譯" : ""))
            draftStatus = ""
            return
        }
        var records = hits.map(\.text)
        if let bank { records.insert(bank.answer, at: 0) }
        let confidence = ReplyConfidence.draft(evidence: hits, bank: bank == nil ? nil : decision.score,
                                               personal: prompt.asksForPastWork, dialogue: !prompt.leadIn.isEmpty)
        let evidence = (records + [prompt.leadIn]).joined(separator: " ")
        let translating = spoken != .english && replyPrompt == InterviewAnswerer.defaultPrompt
        var completed = ""
        do {
            try await answerer.draft(for: prompt, context: records, replyPrompt: replyPrompt) { text in
                guard !Task.isCancelled else { return }
                completed = text
                if !translating {
                    self.answerConfidence = confidence.checked(answer: text, against: evidence)
                    self.draftAnswer = text
                }
            }
            if translating, !completed.isEmpty {
                let r = await localReply(completed)
                guard !Task.isCancelled else { return }
                draftAnswer = r.text
                let scored = confidence.checked(answer: completed, against: evidence)
                answerConfidence = .init(points: max(0, scored.points - 3), basis: scored.basis + (r.translated ? "・翻譯" : "・英文原文"))
            }
            if !Task.isCancelled { draftStatus = "" }
        } catch {
            guard !Task.isCancelled else { return }
            draftAnswer = ""
            draftStatus = (error as? CueError)?.errorDescription ?? "暫時無法產生回覆"
            if bank == nil && records.isEmpty && prompt.asksForPastWork && replyPrompt == InterviewAnswerer.defaultPrompt {
                let reply = await localReply(InterviewAnswerer.hypothetical(for: prompt))
                guard !Task.isCancelled else { return }
                draftAnswer = reply.text
                answerConfidence = confidence
                draftStatus = ""
            }
        }
    }

    func test(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if captions.state == .idle { captions.prepare() }
        captions.addFinal(text)
        receiveForMatching(text)
    }

    func start(using source: AppAudioSource) async {
        guard state == .picking else { return }
        selected = nil
        candidates = []
        lastQuestion = ""
        sourceName = source.name
        state = .preparing
        status = "準備語音轉錄"
        message = "首次使用可能需要準備所選語言的語音模型。"
        memory.reset(); pivotEpoch = UUID(); waiting = []
        captions.reset()
        cancelBankSearch()
        resetDraft()
        if captions.state == .idle { captions.prepare() }
        do {
            guard SpeechTranscriber.isAvailable, let locale = await SpeechTranscriber.supportedLocale(
                equivalentTo: Locale(identifier: spoken.speechLocale)
            ) else { throw CueError("這台 Mac 目前無法轉錄所選語言。") }
            let transcriber = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
            if await AssetInventory.status(forModules: [transcriber]) != .installed {
                _ = try await AssetInventory.reserve(locale: locale)
                if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                    try await request.downloadAndInstall()
                }
            }
            let analyzer = SpeechAnalyzer(modules: [transcriber])
            speech = analyzer
            guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
            else { throw CueError("找不到適合語音轉錄的音訊格式。") }
            let converter = AnalyzerInputConverter(analyzerFormat: format)
            let input = AsyncStream.makeStream(of: AnalyzerInput.self, bufferingPolicy: .bufferingNewest(128))
            continuation = input.continuation
            let output = AudioOutput(converter: converter, continuation: input.continuation) { [weak self] error in
                Task { @MainActor in
                    await self?.handleFailure(error)
                }
            }
            try await analyzer.prepareToAnalyze(in: format)
            try await analyzer.start(inputSequence: input.stream)
            results = Task { [weak self] in
                do {
                    for try await result in transcriber.results {
                        self?.receive(String(result.text.characters), isFinal: result.isFinal)
                    }
                } catch {
                    if !Task.isCancelled {
                        await self?.handleFailure(error)
                    }
                }
            }
            let stream = try AppAudioCapture(source: source)
            capture = stream
            try stream.start(queue: queue, onAudio: output.receive)
            state = .listening
            status = "聆聽中"
            message = "等對方問完，符合題庫的問題會自動顯示。"
        } catch {
            await handleFailure(error)
        }
    }

    private func receive(_ text: String, isFinal: Bool) {
        let next = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard state == .listening, !next.isEmpty else { return }
        if !isFinal {
            captions.updateDraft(next)
            return
        }
        guard next != lastFinal else { return }
        lastFinal = next
        captions.addFinal(next)
        pendingQuestion = [pendingQuestion, next].filter { !$0.isEmpty }.joined(separator: " ")
        pendingTask?.cancel()
        if pendingQuestion.hasSuffix("?") || pendingQuestion.hasSuffix("？") {
            matchPendingQuestion()
        } else {
            pendingTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                self?.matchPendingQuestion()
            }
        }
    }

    private func matchPendingQuestion() {
        let text = pendingQuestion
        pendingQuestion = ""
        receiveForMatching(text)
    }

    private func handleFailure(_ error: Error) async {
        guard state != .idle, state != .stopping else { return }
        await finish(status: "音源中斷", message: error.localizedDescription)
    }

    private func finish(status: String, message: String) async {
        state = .stopping
        pendingTask?.cancel()
        cancelBankSearch()
        captions.updateDraft("")
        draftTask?.cancel()
        draftTask = nil
        draftStatus = ""
        pendingQuestion = ""
        lastFinal = ""
        memory.reset(); pivotEpoch = UUID(); waiting = []
        results?.cancel()
        continuation?.finish()
        capture?.stop()
        if let speech { await speech.cancelAndFinishNow() }
        capture = nil
        speech = nil
        results = nil
        continuation = nil
        sourceName = nil
        self.status = status
        self.message = message
        state = .idle
    }

}
