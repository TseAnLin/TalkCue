import Foundation

/// A retrieval signal, not a calibrated probability or an LLM self-rating.
struct ReplyConfidence: Equatable, Sendable {
    let points: Int
    let basis: String
    var summary: String { "參考信心 \(points)/100 · \(basis)" }

    static func bank(_ score: Double, basis: String) -> Self {
        .init(points: min(98, max(30, Int((score * 100).rounded()))), basis: basis)
    }
    static func draft(evidence: [ReferenceHit], bank: Double?, personal: Bool, dialogue: Bool) -> Self {
        if let bank { return .init(points: min(87, max(50, Int(bank * 100) - 7)), basis: "依題庫調整") }
        if let first = evidence.first {
            return .init(points: min(84, 45 + Int(first.score * 37)), basis: "有參考資料")
        }
        if dialogue && !personal { return .init(points: 60, basis: "依對話推估") }
        return .init(points: personal ? 30 : 38, basis: personal ? "示範答法・無經歷佐證" : "一般建議・待確認")
    }

    func checked(answer: String, against evidence: String) -> Self {
        func numbers(_ s: String) -> Set<String> {
            Set(s.matches(of: /\b\d+(?:[.,]\d+)*(?:%|\b)/).map { String($0.0) })
        }
        if !numbers(answer).subtracting(numbers(evidence)).isEmpty {
            return .init(points: min(points, 35), basis: "數字待確認")
        }
        if points > 55 && answer.range(of: #"\b(need(?:s)? to (?:check|confirm)|not (?:specified|documented)|no (?:data|record)|can.t confirm|is unknown)\b|資料不足|無法確認"#, options: [.regularExpression,.caseInsensitive]) != nil {
            return .init(points: min(points, 55), basis: "部分資訊待確認")
        }
        return self
    }
}

struct ReferenceHit: Sendable {
    let text: String
    let score: Double
    let personal: Bool
}

enum AnswerLens {
    case ownership, validation, cause, tradeoff, outcome, date, risk, approval, general
    init(_ text: String) {
        let s = text.lowercased()
        func has(_ pattern: String) -> Bool { s.range(of: pattern, options: .regularExpression) != nil }
        if has(#"\b(personally|your (own )?(part|contribution|responsibilit\w*)|who (owns?|leads?|is responsible)|what did you (build|develop|implement)|which part .*(you|yours))\b"#) { self = .ownership }
        else if has(#"\b(validat\w*|verif\w*|test(ed|ing)?|how did you know|make sure|how .*check(ed)? (that|whether)|how .*confirm)\b"#) { self = .validation }
        else if has(#"\b(trade-?offs?|choose|chose|alternatives?|instead of|options|decid\w* between)\b"#) { self = .tradeoff }
        else if has(#"\b(root cause|what caused|why did .*fail|diagnos\w*)\b"#) { self = .cause }
        else if has(#"\b(outcome|resulted|impact|how (much|many)|what changed|what was the result)\b"#) { self = .outcome }
        else if has(#"\b(approv\w*|sign.off)\b"#) { self = .approval }
        else if has(#"\b(risks?|blockers?|blocked|dependencies)\b"#) { self = .risk }
        else if has(#"\b(when|deadline|by what date|timeline)\b"#) { self = .date }
        else { self = .general }
    }
    var instruction: String {
        switch self {
        case .ownership: return "Name the owner or the specific contribution asked about. Distinguish individual work from team work."
        case .validation: return "Explain how the result was checked and what it was compared with."
        case .tradeoff: return "Name the alternatives and the deciding reason."
        case .cause: return "State the observed cause and the evidence. Distinguish a suspected cause."
        case .outcome: return "Lead with the supported outcome. Never guess a metric."
        case .date: return "Lead with the known timing or say that timing needs confirmation."
        case .risk: return "Name the relevant risk and the next check."
        case .approval: return "Distinguish what has been approved from what still needs a decision."
        case .general: return "Answer exactly what was asked."
        }
    }
}

struct ConversationMemory {
    private var turns: [(text: String, at: Date, question: Bool)] = []
    mutating func reset() { turns.removeAll() }
    mutating func record(_ text: String, question: Bool, now: Date = Date()) {
        let cleaned = String(text.suffix(550))
        guard !cleaned.isEmpty, turns.last?.text != cleaned else { return }
        turns.append((cleaned, now, question))
        turns = Array(turns.suffix(4))
    }
    func context(for question: String, now: Date = Date()) -> String {
        let fresh = turns.filter { (0...100).contains(now.timeIntervalSince($0.at)) }
        let terms = Set(QuestionMatcher.topicWords(question))
        let pointer = question.range(of: #"\b(that (?:fix|tool|case|decision|project|issue)|those|it work|did it|did that|about that|about the (?:risks?|timing)|what happened next|what changed|tell me more|say more|the outcome|sign(?:ed)? off on (?:it|that)|who owns it|why was that|why not|what about|which one|did you test it)\b"#, options: [.regularExpression,.caseInsensitive]) != nil
        let matching = fresh.filter { !terms.isDisjoint(with: QuestionMatcher.topicWords($0.text)) }
        let selected = (pointer || QuestionMatcher.isClosingInvitation(QuestionMatcher.clean(question).lowercased())) ? Array(fresh.suffix(2)) : Array(matching.filter { !$0.question }.suffix(2))
        return selected.map(\.text).joined(separator: " ")
    }
}

// Recognition and default reply language are configured separately from the UI's caption translation.
enum CaptionLanguage: String, CaseIterable {
    case english = "en", traditionalChinese = "zh-Hant", japanese = "ja", korean = "ko", spanish = "es", french = "fr"
    var label: String {
        switch self { case .english: "English"; case .traditionalChinese: "繁中"; case .japanese: "日本語"; case .korean: "한국어"; case .spanish: "Español"; case .french: "Français" }
    }
    var speechLocale: String {
        switch self { case .english: "en-US"; case .traditionalChinese: "zh-TW"; case .japanese: "ja-JP"; case .korean: "ko-KR"; case .spanish: "es-ES"; case .french: "fr-FR" }
    }
    var shortLabel: String { self == .traditionalChinese ? "繁中" : rawValue.uppercased() }
}

/// Keep simple owner lookups literal. Generating prose can turn "pending" into "delayed".
struct MeetingFact {
    let text: String
    let confidence: ReplyConfidence
    var textForTranslation: String {
        text.replacingOccurrences(of: #"^([\p{Lu}][\p{L}'’-]*(?: [\p{Lu}][\p{L}'’-]*){0,2}) owns "#,
                                  with: "$1 is responsible for ", options: .regularExpression)
    }
    static func owner(for prompt: InterviewPrompt, hits: [ReferenceHit]) -> Self? {
        let q = prompt.question.lowercased()
        guard q.range(of: #"^who (?:owns?|leads?|is (?:the owner|responsible|in charge))\b"#, options:.regularExpression) != nil,
              prompt.relatedAsk == nil, !hits.isEmpty else { return nil }
        let approval = q.range(of: #"\b(?:approv\w*|sign.off)\b"#, options:.regularExpression) != nil
        if q.contains(" and ") || q.contains(",") {
            guard approval, q.range(of: #"\b(?:date|when|why|how|risk|budget|cost|next steps)\b"#, options:.regularExpression) == nil else { return nil }
        }
        let generic: Set<String> = ["own","owns","owner","responsible","lead","leads","charge","still","need","needs","approval","rollout","launch","release","plan","online","project"]
        let subject = Set(QuestionMatcher.topicWords(prompt.referenceQuery)).subtracting(generic)
        guard !subject.isEmpty else { return nil }
        var owners: [(name:String, line:String, next:[String])] = []
        for h in hits {
            let material = h.text.components(separatedBy:" — ").last ?? h.text
            let lines = material.replacingOccurrences(of:#"([.!?])\s+"#, with:"$1\n",options:.regularExpression).components(separatedBy:.newlines)
            for line in lines {
                let clean = line.trimmingCharacters(in:.whitespacesAndNewlines)
                guard let match = clean.firstMatch(of: /^([\p{Lu}][\p{L}'’-]*(?: [\p{Lu}][\p{L}'’-]*){0,2}) (?:owns|leads|is responsible for|is in charge of) (.+)/),
                      !subject.isDisjoint(with: QuestionMatcher.topicWords(String(match.2))) else { continue }
                owners.append((String(match.1),clean,lines))
            }
        }
        guard let owner = owners.first else { return nil }
        if Set(owners.map { $0.name.lowercased() }).count > 1 {
            return Self(text:"I see different owners listed. Could we confirm who is responsible?",
                        confidence:.init(points:32,basis:"資料不一致・待確認"))
        }
        var answer = owner.line
        if approval {
            let rows = owner.next.filter { $0.range(of:#"\b(?:needs?|requires?|awaiting|pending|waiting for)\b.{0,55}\b(?:approval|sign.off)\b"#,options:[.regularExpression,.caseInsensitive]) != nil }
            guard rows.count == 1, let row = rows.first else { return nil }
            if row != owner.line { answer += " " + row }
        }
        return Self(text:answer, confidence:.init(points:82,basis:"文件原文"))
    }
}
