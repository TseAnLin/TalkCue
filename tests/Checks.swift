import Foundation
import Translation
import Speech
import AVFoundation

@main struct Checks {
    @MainActor static func main() async {
        do { try await run() }
        catch { print("FAIL:", error.localizedDescription); exit(1) }
    }
    @MainActor static func run() async throws {
        var passed = 0
        func check(_ ok: Bool, _ name: String) throws {
            guard ok else { throw CueError(name) }; passed += 1; print("PASS", name)
        }
        let bundleURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".build/TalkCue.app")
        guard let appBundle = Bundle(url: bundleURL) else { throw CueError("Build TalkCue.app before running UI resource checks") }
        for (code, caption) in [("en","Live captions"),("zh-Hant","即時翻譯"),("ja","リアルタイム字幕"),("ko","실시간 자막"),("es","Subtítulos en vivo"),("fr","Sous-titres en direct")] {
            let ui = InterfaceCopy(code, resources: appBundle)
            try check(ui("即時翻譯") == caption && !ui.format("題庫 · %d",38).contains("%"), "packaged interface: " + code)
            try check(ui.confidence(.init(points:82,basis:"文件原文・翻譯")).contains("82/100"), "confidence localized: " + code)
        }
        try check(InterfaceCopy("system",preferred:["ko-KR"]).language == .korean && InterfaceCopy("system",preferred:["de-DE","zh-TW"]).language == .traditionalChinese, "follow supported preferred language")
        try check(InterfaceCopy("en",preferred:["ko-KR"]).language == .english && CaptionLanguage.korean.speechLocale == "ko-KR", "explicit UI language independent from recognition")
        try check(PaneSplit.width(for: 270, available: 968) == 310 && PaneSplit.width(for: 940, available: 968) == 630 && PaneSplit.width(for: 540, available: 968) == 540, "drag limits and free resizing in between")
        try check(PaneSplit.width(for: 484, available: 968) == 484 && PaneSplit.width(for: .nan, available: 968) == 484, "equal widths and invalid preference recovery")
        let cache = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: cache) }
        func put(_ file: String, _ text: String) throws -> URL {
            let url = cache.appendingPathComponent(file); try text.write(to: url, atomically: true, encoding: .utf8); return url
        }
        let examples = appBundle.resourceURL!.appendingPathComponent("Examples")
        for (source, dest) in [("sample-profile.txt","resume.txt"),("orion-meeting.md","orion.md")] {
            try FileManager.default.copyItem(at: examples.appendingPathComponent(source), to:cache.appendingPathComponent(dest))
        }
        _ = try put("job.txt", "The new hire should have experience debugging payments deadlocks and designing a payments ledger.")
        let bankURL = try put("agenda.md", "## Who chairs the budget review?\nKai chairs the review.\n## When is the budget review?\nMonday afternoon.")
        let bank = try QuestionBank(url: bankURL)
        let mx = QuestionMatcher(questions: bank.questions)
        try check(bank.questions.count == 2 && mx.selection("Who chairs the budget review?").automatic?.answer.contains("Kai") == true, "portable Markdown bank")
        try check(mx.selection("Tell me about yourself.").automatic == nil, "custom bank doesn't inherit interview aliases")
        var memory = ConversationMemory()
        memory.record("Some LINE messages went missing in our messaging service.", question: false)
        try check(memory.context(for:"How did you know that fix worked?").contains("LINE"), "follow-up preserves subject")
        try check(memory.context(for:"Who owns the Orion rollout?").isEmpty, "independent topic clears irrelevant context")
        try check(memory.context(for:"What about the risks?", now:Date().addingTimeInterval(105)).isEmpty, "context expires")
        let lib = try InterviewContext(folders:[cache])
        let ref = await lib.references(for:"Who owns the Orion rollout and which approval is pending?")
        try check(ref.first?.text.contains("Maya") == true, "meeting owner and approval retrieved")
        let single = try InterviewContext(folders:[cache.appendingPathComponent("resume.txt")])
        try check(single.fileCount == 1, "individual resume import")
        let both = try InterviewContext(folders:[cache, cache.appendingPathComponent("resume.txt")])
        try check(both.fileCount == lib.fileCount, "folder and file overlap deduplicated")
        let life = await lib.references(for:"Which part of the Cedar barcode scanner did you build?",personal:true)
        try check(life.first?.text.contains("packing slips") == true, "past experience uses resume")
        let ownerQuestion = InterviewPrompt(transcript:"Who owns the Orion rollout?")!
        let conflict = MeetingFact.owner(for:ownerQuestion, hits:[
            .init(text:"Maya owns the Orion rollout.",score:0.8,personal:false),
            .init(text:"Kai owns the Orion rollout.",score:0.8,personal:false)])
        try check(conflict?.confidence.points == 32, "conflicting owners prompt a clarification")
        let missing = await lib.references(for:"Tell me about a time you debugged payments deadlocks.",personal:true)
        try check(missing.isEmpty, "job requirements do not become personal experience")
        try check(ReplyConfidence.draft(evidence: [],bank:nil,personal:true,dialogue:false).points < 40, "unsupported example low confidence")
        try check(ReplyConfidence.bank(0.98,basis:"original").checked(answer:"We saved 75%.",against:"We saved time.").points < 40, "unsupported numbers downranked")
        let starter = appBundle.resourceURL!.appendingPathComponent("Examples/starter-questions.md")
        let bundledBank = try QuestionBank(url: starter)
        try check(QuestionMatcher(questions: bundledBank.questions).selection("What is the goal of the pilot?").automatic?.answer.contains("booking form") == true, "bundled starter Q&A")
        let oversize = try put("oversize.txt", "sample")
        do { _ = try ImportLimits.bytes(oversize, maxBytes: 3); throw CueError("limit ignored") } catch is ImportLimits.LimitError { try check(true,"file limit reported") }
        let linked = cache.appendingPathComponent("alias.txt"); try FileManager.default.createSymbolicLink(at: linked,withDestinationURL: oversize)
        try check((try InterviewContext(folders:[linked])).fileCount == 0,"redirected source skipped")
        if CommandLine.arguments.contains("--speech") {
            guard let ko = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier:"ko-KR")) else { throw CueError("Korean ASR unsupported on this Mac") }
            let recognizer = SpeechTranscriber(locale: ko, preset: .progressiveTranscription)
            let assets = await AssetInventory.status(forModules:[recognizer])
            print("Korean speech assets", ko.identifier, assets)
            if assets == .installed {
                let file = cache.appendingPathComponent("korean.aiff"), voice = Process()
                voice.executableURL = URL(fileURLWithPath:"/usr/bin/say")
                voice.arguments = ["-v","Yuna","-o",file.path,"오늘 회의는 몇 시에 시작하나요?"]
                try voice.run(); voice.waitUntilExit()
                try check(voice.terminationStatus == 0, "created offline Korean speech sample")
                let reader = Task { () throws -> String in
                    var text = ""; for try await row in recognizer.results where row.isFinal { text += String(row.text.characters) }; return text
                }
                let analyzer = SpeechAnalyzer(modules:[recognizer])
                try await analyzer.start(inputAudioFile: AVAudioFile(forReading:file), finishAfterFile:true)
                let heard = try await reader.value
                print("Korean ASR:", heard)
                try check(heard.contains("회의") && heard.contains("시작"), "Korean speech transcribed")
            } else { print("SKIP Korean ASR audio: speech pack not installed.") }
        }
        if CommandLine.arguments.contains("--model") {
            // This executable has its own defaults domain; never modify the installed app's settings.
            UserDefaults.standard.set([cache.path],forKey:"referenceFolders")
            UserDefaults.standard.set(bankURL.path,forKey:"selectedQuestionBank")
            UserDefaults.standard.removeObject(forKey: "spokenLanguage")
            let app = InterviewSession()
            func ask(_ question:String, bankExact:Bool = false) async throws -> String {
                let start = Date()
                app.match(question)
                for _ in 0..<600 {
                    if !app.isCheckingBank && (bankExact && app.selected != nil || !app.draftAnswer.isEmpty && app.draftStatus.isEmpty) { break }
                    if !app.isCheckingBank && !app.draftStatus.isEmpty && app.draftStatus != "產生回覆中" { throw CueError(app.draftStatus) }
                    try await Task.sleep(for:.milliseconds(80))
                }
                let t = bankExact ? (app.selected?.answer ?? "") : app.draftAnswer
                print("ANSWER",question,"→",t,"|", (bankExact ? app.bankConfidence : app.answerConfidence)?.summary ?? app.draftStatus,"|",String(format:"%.2fs",Date().timeIntervalSince(start)))
                return t
            }
            let exact = try await ask("Who chairs the budget review?",bankExact:true)
            try check(exact.contains("Kai") && app.bankConfidence?.points == 98, "instant prepared answer")
            let fromNotes = try await ask("Who owns the Orion rollout, and what still needs approval?")
            try check(fromNotes.localizedCaseInsensitiveContains("Maya") && fromNotes.localizedCaseInsensitiveContains("finance"), "both parts of the meeting question answered")
            try check(app.answerConfidence?.basis == "文件原文" && !fromNotes.localizedCaseInsensitiveContains("delay"), "pending approval stays literal")
            app.saveReplyPrompt("Answer in two short lines: first the owner, then the approval. Use plain English.")
            let custom = try await ask("Who owns the Orion rollout, and what still needs approval?")
            try check(custom.localizedCaseInsensitiveContains("Maya") && custom.localizedCaseInsensitiveContains("finance") && app.answerConfidence?.basis != "文件原文", "custom prompt uses actual model and both facts")
            app.saveReplyPrompt(InterviewAnswerer.defaultPrompt)
            let fromCV = try await ask("Which part of the Cedar barcode scanner did you build?")
            try check(fromCV.localizedCaseInsensitiveContains("scanner") && (app.answerConfidence?.points ?? 0) > 45, "live model uses resume")
            let sample = try await ask("How did you test the Cedar barcode scanner?")
            try check(sample.localizedCaseInsensitiveContains("packing slip"), "README interview example uses actual sample file")
            let fromNone = try await ask("Tell me about a time you debugged payments deadlocks.")
            try check(!fromNone.isEmpty && (app.answerConfidence?.points ?? 100) <= 38, "live model gives labeled hypothetical")
            app.match("Finance has not approved the Orion rollout yet.")
            let follow = try await ask("Who owns it?")
            try check(follow.localizedCaseInsensitiveContains("Maya"), "follow-up uses the meeting subject")
            if CommandLine.arguments.contains("--languages") {
                for lang in CaptionLanguage.allCases {
                    let speech = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: lang.speechLocale))
                    let avail = lang == .english ? "direct" : String(describing: await LanguageAvailability().status(from: Locale.Language(identifier:lang.rawValue), to: Locale.Language(identifier:"en")))
                    print("LOCALE",lang.rawValue,speech?.identifier ?? "unavailable",avail)
                }
                let ko = Locale.Language(identifier:"ko"), zh = Locale.Language(identifier:"zh-Hant")
                let captionStrategy = await LocalTranslation.strategy(from: ko, to: zh)
                if await LanguageAvailability(preferredStrategy:captionStrategy).status(from: ko,to: zh) == .installed {
                    let t = TranslationSession(installedSource:ko,target:zh,preferredStrategy:captionStrategy)
                    let result = try await t.translate("회의는 내일 아침에 시작합니다.").targetText
                    print("KO → zh-Hant", result)
                    try check(result.contains("明") && result.contains("會"), "Korean to Traditional Chinese captions")
                } else { print("SKIP Korean to Traditional Chinese: language pack not installed.") }
                let examples: [(CaptionLanguage,String,[String])] = [
                    (.traditionalChinese,"誰負責 Orion 的上線計畫？",["負責","管理","主導","擁有"]),
                    (.japanese,"Orion のリリースの責任者は誰ですか？",["です","ます","担当","責任"]),
                    (.korean,"Orion 출시를 담당하는 사람은 누구인가요?",["담당","책임","맡","관리"]),
                    (.spanish,"¿Quién es responsable del lanzamiento de Orion?",["responsable","a cargo","encarga"]),
                    (.french,"Qui est responsable du lancement d’Orion ?",["responsable","charge","dirige"])
                ]
                for (language,question,expected) in examples {
                    let source = Locale.Language(identifier:language.rawValue), en = Locale.Language(identifier:"en")
                    let strategy = await LocalTranslation.strategy(from:source,to:en)
                    let reverse = await LocalTranslation.strategy(from:en,to:source)
                    guard await LanguageAvailability(preferredStrategy:strategy).status(from:source,to:en) == .installed,
                          await LanguageAvailability(preferredStrategy:reverse).status(from:en,to:source) == .installed else {
                        print("SKIP missing language pack:",language.rawValue); continue
                    }
                    app.setSpoken(language)
                    let translator = TranslationSession(installedSource:source,target:en,preferredStrategy:strategy)
                    do {
                        let preview = try await translator.translate(question).targetText
                        print("RAW TRANSLATION", language.rawValue, preview)
                    } catch { print("TRANSLATION UNAVAILABLE",language.rawValue,error); throw error }
                    let listener = Task { await app.translateQuestions(using:translator) }
                    app.test(question)
                    for _ in 0..<350 {
                        if !app.draftAnswer.isEmpty && app.draftStatus.isEmpty { break }
                        try await Task.sleep(for:.milliseconds(80))
                    }
                    let reply = app.draftAnswer
                    print(language.rawValue,app.lastQuestion,"→",reply,"status",app.draftStatus,app.pivotError)
                    listener.cancel(); app.setSpoken(.english)
                    let name = ["Maya","瑪","馬雅","玛","マヤ","マイア","마야","마이아","마이어"].contains { reply.localizedCaseInsensitiveContains($0) }
                    try check(name && expected.contains { reply.localizedCaseInsensitiveContains($0) }, "question, retrieval and localized reply: " + language.rawValue)
                }
            }
            UserDefaults.standard.removeObject(forKey:"selectedQuestionBank")

        }
        print("OK",passed,"checks")
    }
}
