import Foundation
import NaturalLanguage

struct InterviewQuestion: Identifiable, Equatable, Sendable {
    let id: String
    let prompt: String
    let keywords: [String]
    let answer: String
}

struct QuestionBank {
    static let defaultURL = Bundle.main.resourceURL!.appendingPathComponent("Examples/starter-questions.md")

    let questions: [InterviewQuestion]

    init(url: URL = Self.defaultURL) throws {
        let content = try ImportLimits.text(url, maxBytes: 512 * 1024)
        let headings = /^### (Q[0-9]+) · (.+)$/
        let closing = "### Closing"
        let followUp = "#### Follow-up — "
        let keywordPrefix = "> **Keywords** — "
        var items: [InterviewQuestion] = []
        var questionID = ""
        var heading: (id: String, prompt: String)?
        var followUpNumber = 0
        var keywords: [String] = []
        var answer: [String] = []
        var readingAnswer = false

        func finishQuestion() {
            if let heading, !keywords.isEmpty {
                let text = answer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    items.append(.init(id: heading.id, prompt: heading.prompt, keywords: keywords, answer: text))
                }
            }
            heading = nil
            keywords = []
            answer = []
            readingAnswer = false
        }

        for line in content.components(separatedBy: .newlines) {
            if let match = line.wholeMatch(of: headings) {
                finishQuestion()
                questionID = String(match.1)
                followUpNumber = 0
                heading = (questionID, String(match.2))
            } else if line.hasPrefix(followUp), !questionID.isEmpty {
                finishQuestion()
                followUpNumber += 1
                heading = ("\(questionID).\(followUpNumber)", String(line.dropFirst(followUp.count)))
            } else if line == "---" || line.hasPrefix("## ") || line == closing {
                finishQuestion()
            } else if heading != nil {
                if line.hasPrefix(keywordPrefix) {
                    keywords = line.dropFirst(keywordPrefix.count).components(separatedBy: " · ")
                } else if line.trimmingCharacters(in: .whitespaces) == "**Answer**" {
                    readingAnswer = true
                } else if readingAnswer {
                    answer.append(line)
                }
            }
        }
        finishQuestion()
        // Portable meeting notes: one Markdown heading per question followed by its answer.
        if items.isEmpty {
            var title: String?
            var body: [String] = []
            func addSimpleItem() {
                let reply = body.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if let title, !reply.isEmpty {
                    items.append(.init(id: String(format: "Q%02d", items.count + 1), prompt: title, keywords: [], answer: reply))
                }
                body = []; title = nil
            }
            for line in content.components(separatedBy: .newlines) {
                if line.range(of: #"^#{1,6}\s+"#, options: .regularExpression) != nil {
                    addSimpleItem()
                    let h = line.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
                    if QuestionMatcher.isQuestion(h) { title = h }
                } else if title != nil { body.append(line) }
            }
            addSimpleItem()
        }
        guard !items.isEmpty else {
            throw NSError(domain: "InterviewCue", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "找不到問答。請用 Markdown 標題寫英文問題，下一行寫回答。",
            ])
        }
        guard items.count <= 500 else { throw ImportLimits.exceeded }
        questions = items
    }
}

struct InterviewPrompt: Sendable {
    enum Intent {
        case closing, handoff, verification, prioritization, general

        var guidance: String {
            switch self {
            case .closing: return "Ask one relevant follow-up about the subject under discussion."
            case .handoff: return "Say what information you would share: what looked unusual, where or when it happened, and the evidence or next check. Leave the cause open if unknown."
            case .verification: return "Explain what you checked and what you compared it with. Use a pass condition or an observed result only if it is supported."
            case .prioritization: return "State the most relevant criterion for the choice, taking urgency, impact, and effort into account."
            case .general: return "Answer the specific final ask. Use any preceding scenario to understand what it refers to."
            }
        }
    }

    let question: String
    let leadIn: String
    let relatedAsk: String?

    init?(transcript: String, earlierContext: String = "") {
        let sentences = transcript.replacingOccurrences(
            of: #"([.?!])\s+"#, with: "$1\n", options: .regularExpression
        ).components(separatedBy: .newlines)
        guard let position = sentences.lastIndex(where: QuestionMatcher.isQuestion) else { return nil }
        question = QuestionMatcher.clean(sentences[position])
        relatedAsk = sentences[..<position].suffix(2).last(where: QuestionMatcher.isQuestion).map(QuestionMatcher.clean)
        leadIn = ([earlierContext] + Array(sentences[..<position].suffix(2)))
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    var intent: Intent {
        let words = question.lowercased()
        if QuestionMatcher.isClosingInvitation(words) { return .closing }
        if words.range(of: #"\bwhat (?:would you (?:tell|send|share|include|report|put)|(?:details|information|evidence) (?:would|do) you (?:include|share|send|provide))\b"#,
                       options: .regularExpression) != nil,
           text.range(of: #"\b(?:process engineer|process step|unusual|defect|inspection|anomaly|affected lot|handover|handoff)\b"#,
                      options: [.regularExpression, .caseInsensitive]) != nil { return .handoff }
        if words.range(of: #"\b(?:how .{0,80}\b(?:test|verify|validate|make sure|check (?:that|whether|if))|what (?:would|did) you (?:test|check|compare))\b"#,
                       options: .regularExpression) != nil { return .verification }
        if words.range(of: #"\b(?:automate first|prioriti[sz]e|decide what to (?:automate|work on))\b"#,
                       options: .regularExpression) != nil { return .prioritization }
        return .general
    }

    var text: String { [leadIn, question].filter { !$0.isEmpty }.joined(separator: " ") }

    var referenceQuery: String {
        [question, String(leadIn.suffix(280))].filter { !$0.isEmpty }.joined(separator: " ")
    }

    var asksForPastWork: Bool {
        [relatedAsk, question].compactMap { $0 }.joined(separator: " ").range(of: #"\b(?:tell (?:me|us) about a time|give (?:me|us) an example|describe (?:a time|your experience)|have you (?:ever|worked|built|led|used)|(?:how|why|what|when|which) did (?:you|your team)|did you|your (?:past|previous|experience|internship|contribution)|you personally|you (?:built|worked on)|your role (?:at|in))\b"#,
                   options: [.regularExpression, .caseInsensitive]) != nil
    }
}

struct QuestionMatch: Identifiable, Sendable {
    let question: InterviewQuestion
    let distance: Double
    var id: String { question.id }
}

struct BankDecision {
    let automatic: InterviewQuestion?
    let candidates: [QuestionMatch]
    let score: Double
    let basis: String
    let adapt: Bool
    init(_ answer: InterviewQuestion? = nil, _ score: Double = 0, _ basis: String = "", adapt: Bool = false, candidates: [QuestionMatch] = []) {
        self.automatic = answer; self.candidates = candidates; self.score = score; self.basis = basis; self.adapt = adapt
    }
}

actor QuestionBankSearch {
    nonisolated let questions: [InterviewQuestion]
    private let matcher: QuestionMatcher

    init(questions: [InterviewQuestion]) {
        self.questions = questions
        matcher = QuestionMatcher(questions: questions)
    }

    func selection(_ prompt: InterviewPrompt) -> BankDecision {
        guard !Task.isCancelled else { return BankDecision() }
        return matcher.selection(prompt)
    }
}

struct QuestionMatcher {
    private struct IndexedQuestion {
        let question: InterviewQuestion
        let phrases: [IndexedPhrase]
        let answerTopics: Set<String>
    }

    private struct IndexedPhrase {
        let key: String
        let vector: [Double]?
        let topics: Set<String>
    }

    let questions: [InterviewQuestion]
    private let embedding: NLEmbedding?
    private let index: [IndexedQuestion]
    private let termFrequency: [String: Int]
    init(questions: [InterviewQuestion]) {
        let embedding = NLEmbedding.sentenceEmbedding(for: .english)
        self.questions = questions
        self.embedding = embedding
        let entries = questions.map { question in
            let examples = [Self.clean(question.prompt)]
            return IndexedQuestion(question: question, phrases: examples.map { example in
                IndexedPhrase(key: Self.exactKey(example), vector: Self.unitVector(embedding?.vector(for: example)),
                              topics: Set(Self.topicWords(example)))
            }, answerTopics: Set(Self.topicWords(question.answer)))
        }
        index = entries
        termFrequency = entries.reduce(into: [:]) { counts, entry in
            for term in entry.answerTopics.union(entry.phrases.reduce(into: Set<String>()) { $0.formUnion($1.topics) }) {
                counts[term, default: 0] += 1
            }
        }
    }

    func rank(_ text: String, context: String = "") -> [QuestionMatch] {
        let query = Self.clean(text)
        let key = Self.exactKey(query)
        guard !key.isEmpty else { return [] }
        let exact = index.filter { $0.phrases.contains { $0.key == key } }
        if !exact.isEmpty {
            return exact.map { QuestionMatch(question: $0.question, distance: 0) }
        }
        guard key.split(separator: " ").count >= 3,
              let vector = Self.unitVector(embedding?.vector(for: query))
        else { return [] }
        let words = Set(Self.topicWords(query))
        let here = Set(Self.topicWords(context))
        let lens = AnswerLens(query)
        return index.compactMap { entry in
            let overlapAnswer = words.intersection(entry.answerTopics).count
            let contextOverlap = here.intersection(entry.answerTopics).count
            let rare = words.intersection(entry.answerTopics).filter { (termFrequency[$0] ?? 0) <= max(2, index.count / 8) }.count
            let ownLens = AnswerLens(entry.question.prompt)
            let bias = lens == .general ? 0 : (ownLens == lens ? 0.14 : (ownLens == .general ? 0 : -0.14))
            let phraseScore = entry.phrases.compactMap { phrase -> Double? in
                guard let reference = phrase.vector else { return nil }
                let shared = words.intersection(phrase.topics).count
                guard shared >= 2 || (shared >= 1 && (overlapAnswer >= 2 || contextOverlap >= 2)) || (lens == ownLens && lens != .general && overlapAnswer >= 2) else { return nil }
                let similarity = zip(vector, reference).reduce(0.0) { $0 + $1.0 * $1.1 }
                let overlap = 2 * Double(shared) / Double(words.count + phrase.topics.count)
                return min(0.92, similarity * 0.71 + overlap * 0.20 + min(Double(overlapAnswer) / Double(max(3, words.count)), 1) * 0.14 + min(Double(contextOverlap) * 0.022, 0.085) + bias)
            }.max()
            // Two distinctive answer terms (e.g. workers + queue) can identify a story even if its title is generic.
            let bodyScore: Double? = rare >= 2 && overlapAnswer >= 2
                ? min(0.85, 0.48 + min(0.18, Double(rare) * 0.055) + min(0.13, Double(overlapAnswer) * 0.025) + min(0.07, Double(contextOverlap) * 0.018) + (lens == .ownership && ownLens != .ownership ? -0.12 : 0))
                : nil
            let score = [phraseScore, bodyScore].compactMap { $0 }.max()
            return score.map { QuestionMatch(question: entry.question, distance: max(0, 1 - $0)) }
        }
        .sorted { ($0.distance, $0.id) < ($1.distance, $1.id) }
    }

    static func unitVector(_ values: [Double]?) -> [Double]? {
        guard let values else { return nil }
        let length = sqrt(values.reduce(0) { $0 + $1 * $1 })
        guard length > 0 else { return nil }
        return values.map { $0 / length }
    }

    private static let genericWords = Set("""
        about after all also and any are been before between can could did didn does done during example first for from get give had has have how
        into just kind like make more most much one our out own same some tell than that the their them then there they
        think this through time use used using want was were what when where which who why will with work worked would
        you your
        """.split(whereSeparator: \.isWhitespace).map(String.init))
    private static let shortTopics: Set<String> = ["ai", "ml", "qa", "qr"]

    static func topicWords(_ text: String) -> [String] {
        exactKey(text).split(separator: " ").compactMap { raw in
            let word = String(raw)
            guard (word.count >= 3 || shortTopics.contains(word)), !genericWords.contains(word) else { return nil }
            return word.count > 4 && word.hasSuffix("s") ? String(word.dropLast()) : word
        }
    }

    func selection(_ text: String) -> BankDecision {
        guard let prompt = InterviewPrompt(transcript: text) else { return BankDecision() }
        return selection(prompt)
    }

    func selection(_ prompt: InterviewPrompt) -> BankDecision {
        for text in [prompt.text, prompt.question] {
            let key = Self.exactKey(text)
            let exact = index.filter { $0.phrases.contains { $0.key == key } }
            if exact.count == 1 {
                let answer = exact[0].question
                let original = Self.exactKey(Self.clean(answer.prompt)) == key
                return BankDecision(answer, original ? 0.98 : 0.94, original ? "題庫原題" : "已知改寫", adapt: !original)
            }
        }
        let ranked = rank(prompt.question, context: prompt.leadIn)
        guard let first = ranked.first else { return BankDecision() }
        let margin = (ranked.dropFirst().first?.distance ?? 1) - first.distance
        if first.distance <= 0.47, margin >= 0.065 {
            return BankDecision(first.question, min(0.92, 1 - first.distance + min(margin, 0.12)), "題意相近", adapt: true)
        }
        return BankDecision(candidates: Array(ranked.filter { $0.distance <= 0.58 }.prefix(2)))
    }

    static func isQuestion(_ text: String) -> Bool {
        let cleaned = clean(text)
        if cleaned.contains("?") { return true }
        if cleaned.range(of: #"^(?:after|before|if|when)\b.{1,160}\b(?:what|how|why|which) (?:would|did|do|could) you\b"#,
                         options: [.regularExpression, .caseInsensitive]) != nil { return true }
        if cleaned.range(of: #"^(?:who|what|when|where|why|how|which) (?:i|you|we|they|he|she|it)\b"#,
                         options: [.regularExpression, .caseInsensitive]) != nil { return false }
        return cleaned.range(
            of: #"^(who|what|when|where|why|how|which|is there|any questions|(?:can|could|would|should|do|did|are|have|will) (?:you|we)|is (?:it|the)|does (?:it|the)|tell me|tell us|walk me through|describe|give me|introduce yourself)\b"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil
    }

    static func isClosingInvitation(_ question: String) -> Bool {
        let invitation = #"^(?:what (?:other )?questions do you have for (?:me|us|the (?:team|panel))|(?:do you have )?any (?:other )?questions(?: for (?:me|us|the (?:team|panel)))?|is there anything (?:else )?you(?:'d| would) like to ask(?: (?:me|us))?)"#
        let role = #"(?: about (?:the|this|our) (?:role|team|position|job)(?: or the (?:role|team))?)?"#
        return question.range(of: invitation + role + #"[?.! ]*$"#,
                              options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func normalizeSpeech(_ value: String) -> String {
        value
    }

    static func clean(_ value: String) -> String {
        normalizeSpeech(value).trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: #"^(?:good (?:morning|afternoon|evening)|hello|hi|hey)(?:\s+[\w'-]+){0,2}(?:[,!.]\s*|\s+(?=(?:please|could|can|would|introduce|tell)\b))"#,
                                  with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"^(?:(?:okay|ok|so|please|briefly|breifly)\b[,\s]*)+"#,
                                  with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"^(?:[\w'-]+[,\s]+){0,4}?(?:before|as) we (?:wrap(?: things)? up|finish|close|end)[,:\s]+"#,
                                  with: "", options: [.regularExpression, .caseInsensitive])
    }

    private static func exactKey(_ value: String) -> String {
        value.lowercased().replacingOccurrences(of: #"[^a-z0-9]+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }
}
