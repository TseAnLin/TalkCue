import Foundation
import NaturalLanguage
import PDFKit
import Translation

actor InterviewContext {
    private struct Passage {
        let personal: Bool
        let excerpt: String
        let terms: Set<String>
        let vector: [Double]?
        let isChinese: Bool
    }

    private struct SearchQuery {
        let words: Set<String>
        let vector: [Double]?
    }

    nonisolated let fileCount: Int
    private let passages: [Passage]
    private let frequencies: [String: Int]
    private let english = NLEmbedding.sentenceEmbedding(for: .english)
    private let chinese = NLEmbedding.sentenceEmbedding(for: .traditionalChinese)
    private let hasChinese: Bool
    private var translator: TranslationSession?

    nonisolated let unavailableFolders: [URL]

    init(folders: [URL]) throws {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        var indexed: [Passage] = []
        var visited = 0
        var documents = 0
        var seenFiles: Set<String> = []
        var unavailable: [URL] = []
        let enIndex = english, zhIndex = chinese
        func addFile(_ file: URL) throws {
            guard ["md","markdown","txt","pdf"].contains(file.pathExtension.lowercased()),
                  seenFiles.insert(file.standardizedFileURL.path).inserted else { return }
            guard documents < 150 else { throw ImportLimits.exceeded }
            let parts: [(String,String)]
            do { parts = try Self.readSections(file) }
            catch is ImportLimits.LimitError { throw ImportLimits.exceeded }
            catch is CancellationError { throw CancellationError() }
            catch { unavailable.append(file); return }
            guard !parts.isEmpty else { return }
            documents += 1
            let name = file.deletingPathExtension().lastPathComponent
            let profile = name.range(of: #"(resume|résumé|履歷|自傳|經歷|curriculum|(?:^|[ _-])cv(?:$|[ _-]))"#, options: [.regularExpression, .caseInsensitive]) != nil
            for (heading, text) in parts {
                for part in Self.chunks(text) {
                    try Task.checkCancellation()
                    guard indexed.count < 2500 else { throw ImportLimits.exceeded }
                    let search = [heading, part].filter { !$0.isEmpty }.joined(separator: ". ")
                    let isChinese = Self.containsChinese(String(search.prefix(180)))
                    let embedding = isChinese ? zhIndex : enIndex
                    indexed.append(Passage(
                        personal: profile || part.range(of: #"\bI (?:built|created|developed|wrote|worked|led|implemented|trained|tested|designed|was responsible|managed)\b|我(?:曾|負責|開發|設計)"#, options: [.regularExpression,.caseInsensitive]) != nil,
                        excerpt: heading.isEmpty ? part : String(heading.prefix(110)) + " — " + part,
                        terms: Self.words(search, chinese: isChinese),
                        vector: QuestionMatcher.unitVector(embedding?.vector(for: String(search.prefix(550)))),
                        isChinese: isChinese
                    ))
                }
            }
        }
        for source in folders {
            try Task.checkCancellation()
            let folder = source.standardizedFileURL.resolvingSymlinksInPath()
            guard folder.path == source.standardizedFileURL.path else { unavailable.append(source); continue }
            let kind = try? folder.resourceValues(forKeys: [.isDirectoryKey,.isRegularFileKey])
            if kind?.isRegularFile == true {
                if FileManager.default.isReadableFile(atPath: folder.path) { try addFile(folder) }
                else { unavailable.append(source) }
                continue
            }
            guard kind?.isDirectory == true, FileManager.default.isReadableFile(atPath: folder.path),
                  let files = FileManager.default.enumerator(at:folder, includingPropertiesForKeys:Array(keys),
                        options:[.skipsHiddenFiles,.skipsPackageDescendants]) else { unavailable.append(source); continue }
            for case let file as URL in files {
                try Task.checkCancellation()
                visited += 1; guard visited <= 5000 else { throw ImportLimits.exceeded }
                guard let props = try? file.resourceValues(forKeys:keys) else { continue }
                if props.isSymbolicLink == true { files.skipDescendants(); continue }
                if props.isRegularFile == true { try addFile(file) }
            }
        }
        unavailableFolders = unavailable
        passages = indexed
        frequencies = indexed.reduce(into: [:]) { counts, p in
            for term in p.terms { counts[term, default: 0] += 1 }
        }
        fileCount = documents
        hasChinese = indexed.contains(where: \.isChinese)
    }

    func references(for question: String, personal: Bool = false) async -> [ReferenceHit] {
        guard !passages.isEmpty, !Task.isCancelled else { return [] }
        let query = SearchQuery(words: Self.words(question, chinese: false),
                                vector: QuestionMatcher.unitVector(english?.vector(for: question)))
        let direct = rank(query, personal: personal)
        guard hasChinese, (direct.first?.score ?? 0) < 0.55 else { return excerpts(from: direct) }

        if translator == nil {
            translator = TranslationSession(
                installedSource: Locale.Language(identifier: "en"),
                target: Locale.Language(identifier: "zh-Hant"), preferredStrategy: .lowLatency
            )
        }
        guard let translator, await translator.isReady,
              let translated = try? await translator.translate(question).targetText
        else { return excerpts(from: direct) }
        guard !Task.isCancelled else { return [] }
        let translatedQuery = SearchQuery(words: Self.words(translated, chinese: true),
                                          vector: QuestionMatcher.unitVector(chinese?.vector(for: translated)))
        return excerpts(from: rank(query, translated: translatedQuery, personal: personal))
    }

    private func rank(_ query: SearchQuery, translated: SearchQuery? = nil, personal: Bool) -> [(passage: Passage, score: Double)] {
        func weights(_ tokens: Set<String>) -> [String: Double] {
            Dictionary(uniqueKeysWithValues: tokens.map { ($0, 1 + log(1 + Double(passages.count) / Double(1 + (frequencies[$0] ?? 0)))) })
        }
        let englishWeights = weights(query.words), otherWeights = weights(translated?.words ?? [])
        let englishTotal = max(1, englishWeights.values.reduce(0,+)), otherTotal = max(1, otherWeights.values.reduce(0,+))
        return passages.compactMap { passage -> (Passage, Double)? in
            if personal && !passage.personal { return nil }
            let zh = passage.isChinese ? translated : nil
            let vector = passage.isChinese ? zh?.vector : query.vector
            let enMatches = query.words.intersection(passage.terms).count
            let zhMatches = zh?.words.intersection(passage.terms).count ?? 0
            let shared = max(enMatches, zhMatches)
            let local = zhMatches > enMatches
            let tokenWeights = local ? otherWeights : englishWeights
            let coverage = tokenWeights.reduce(0.0) { $0 + (passage.terms.contains($1.key) ? $1.value : 0) }
                / (local ? otherTotal : englishTotal)
            let similarity = Self.similarity(vector, passage.vector)
            guard (shared >= 2 && coverage >= 0.24) ||
                    (shared >= 1 && similarity >= 0.57) ||
                    similarity >= 0.81
            else { return nil }
            if personal && !(shared >= 2 && coverage >= 0.22 || similarity >= 0.75 && shared >= 1) { return nil }
            return (passage, max(0, similarity) * 0.51 + coverage * 0.49)
        }.sorted { $0.1 > $1.1 }
    }

    private func excerpts(from ranked: [(passage: Passage, score: Double)]) -> [ReferenceHit] {
        guard let best = ranked.first else { return [] }
        func hit(_ r: (passage: Passage, score: Double)) -> ReferenceHit {
            .init(text: r.passage.excerpt, score: r.score, personal: r.passage.personal)
        }
        var excerpts = [hit(best)]
        if let other = ranked.dropFirst().first(where: {
            $0.score >= best.score * 0.85 && $0.passage.excerpt != best.passage.excerpt
        }) {
            excerpts.append(hit(other))
        }
        return excerpts
    }

    private static func readSections(_ url: URL) throws -> [(String, String)] {
        switch url.pathExtension.lowercased() {
        case "pdf":
            guard let document = PDFDocument(data: try ImportLimits.bytes(url, maxBytes: 12 * 1024 * 1024)) else { return [] }
            guard document.pageCount <= 200 else { throw ImportLimits.exceeded }
            var extracted = 0
            var sections: [(String, String)] = []
            for index in 0..<document.pageCount {
                try Task.checkCancellation()
                if let text = document.page(at: index)?.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    extracted += text.utf8.count; guard extracted <= 2 * 1024 * 1024 else { throw ImportLimits.exceeded }
                    sections.append(("", text))
                }
            }
            return sections
        case "md", "markdown", "txt":
            let text = try ImportLimits.text(url, maxBytes: 2 * 1024 * 1024)
            if text.contains("> **Keywords**"), let bank = try? QuestionBank(url: url) {
                return bank.questions.map { ($0.prompt, $0.answer) }
            }
            var sections: [(String, String)] = []
            var heading = ""
            var body: [String] = []
            for line in text.components(separatedBy: .newlines) {
                if line.range(of: #"^#{1,6}\s+"#, options: .regularExpression) != nil {
                    if !body.isEmpty { sections.append((heading, body.joined(separator: "\n"))) }
                    body = []
                    heading = line.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
                } else {
                    body.append(line)
                }
            }
            if !body.isEmpty { sections.append((heading, body.joined(separator: "\n"))) }
            return sections
        default:
            return []
        }
    }

    private static func chunks(_ text: String) -> [String] {
        var remaining = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)[...]
        var chunks: [String] = []
        while !remaining.isEmpty {
            let prefix = remaining.prefix(650)
            let end: String.Index
            if prefix.endIndex < remaining.endIndex, let split = prefix.lastIndex(of: " "),
               prefix.distance(from: prefix.startIndex, to: split) >= 380 {
                end = split
            } else {
                end = prefix.endIndex
            }
            let chunk = remaining[..<end].trimmingCharacters(in: .whitespacesAndNewlines)
            if !chunk.isEmpty { chunks.append(chunk) }
            remaining = remaining[end...].drop(while: \.isWhitespace)
        }
        return chunks
    }

    private static func similarity(_ first: [Double]?, _ second: [Double]?) -> Double {
        guard let first, let second, first.count == second.count else { return 0 }
        return zip(first, second).reduce(0) { $0 + $1.0 * $1.1 }
    }

    private static func containsChinese(_ text: String) -> Bool {
        text.unicodeScalars.lazy.filter { (0x3400...0x9FFF).contains(Int($0.value)) }.prefix(8).count == 8
    }

    private static func words(_ text: String, chinese: Bool) -> Set<String> {
        var english = Set(QuestionMatcher.topicWords(text))
        let normalized = text.lowercased()
        // Align common meeting terms, including literal translations from other languages.
        let concepts: [(String, String)] = [
            ("@owner", #"\b(?:owns?|owner|responsible|accountable|in charge|leads?)\b|負責|承辦"#),
            ("@release", #"\b(?:rollout|roll.out|release|launch|go.live|deployment)\b|上線|推出|部署"#),
            ("@approve", #"\b(?:approv\w*|sign.off|authorization)\b|核准|批准|簽核"#),
            ("@risk", #"\b(?:risk[s]?|blocker[s]?|obstacle[s]?)\b|風險|阻礙"#),
            ("@deadline", #"\b(?:deadline|due date|timeframe|timeline)\b|截止|時程"#),
            ("@test", #"\b(?:tested|testing|validate[d]?|verify|verified|verification)\b|測試|驗證"#)]
        for (key, pattern) in concepts where normalized.range(of: pattern, options: .regularExpression) != nil { english.insert(key) }
        guard chinese else { return english }
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.setLanguage(.traditionalChinese)
        tokenizer.string = text
        let words = tokenizer.tokens(for: text.startIndex..<text.endIndex)
            .map { String(text[$0]) }.filter { word in
                word.unicodeScalars.filter { (0x3400...0x9FFF).contains(Int($0.value)) }.count >= 2
            }
        return english.union(words)
    }
}
