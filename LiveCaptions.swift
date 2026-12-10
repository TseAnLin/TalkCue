import Combine
import Foundation
import Translation

struct CaptionLine: Identifiable {
    let id = UUID()
    let time = Date()
    let original: String
    var translation: String?
}

@MainActor
final class LiveCaptions: ObservableObject {
    enum State: Equatable {
        case idle, preparing, ready, failed
    }

    @Published private(set) var lines: [CaptionLine] = []
    @Published private(set) var draft = ""
    @Published private(set) var state: State = .idle
    @Published private(set) var configuration: TranslationSession.Configuration?

    private var requests: AsyncStream<String>.Continuation?
    private var scheduled: Set<String> = []
    private var cache: [String: String] = [:]
    private var workerID: UUID?
    private var configurationID = UUID()

    @Published private(set) var target = CaptionLanguage(rawValue: UserDefaults.standard.string(forKey: "captionTarget") ?? "") ?? .traditionalChinese

    private(set) var source = CaptionLanguage(rawValue: UserDefaults.standard.string(forKey: "spokenLanguage") ?? "") ?? .english
    func setSource(_ value: CaptionLanguage) {
        source = value
        reset()
        configure()
    }
    func setTarget(_ value: CaptionLanguage) {
        guard value != target else { return }
        target = value
        UserDefaults.standard.set(value.rawValue, forKey: "captionTarget")
        configure()
    }
    private func configure() {
        configurationID = UUID()
        workerID = nil
        requests?.finish()
        requests = nil
        cache.removeAll()
        scheduled.removeAll()
        for i in lines.indices { lines[i].translation = nil }
        guard source != target else { configuration = nil; state = .ready; return }
        state = .preparing
        configureTranslationPair()
    }

    func prepare() {
        guard state == .idle || state == .failed else { return }
        guard source != target else { state = .ready; return }
        state = .preparing
        if var configuration {
            configuration.invalidate()
            self.configuration = configuration
        } else {
            configureTranslationPair()
        }
    }

    private func configureTranslationPair() {
        let id = UUID(); configurationID = id
        let from = Locale.Language(identifier: source.rawValue), to = Locale.Language(identifier: target.rawValue)
        Task {
            let strategy = await LocalTranslation.strategy(from: from, to: to)
            guard configurationID == id else { return }
            configuration = TranslationSession.Configuration(source: from, target: to, preferredStrategy: strategy)
        }
    }

    func updateDraft(_ text: String) {
        guard draft != text else { return }
        draft = text
        // A complete-looking preview can start translation, but only matching final text may display it.
        if text.hasSuffix("?") || text.hasSuffix(".") {
            enqueue(text)
        }
    }

    func addFinal(_ english: String) {
        draft = ""
        if lines.last?.original != english {
            lines.append(CaptionLine(original: english, translation: cache[english]))
            if lines.count > 3 { lines.removeFirst() }
        }
        enqueue(english)
    }

    func reset() {
        lines = []
        draft = ""
    }

    func translate(using session: TranslationSession) async {
        let id = UUID()
        workerID = id
        let stream = AsyncStream.makeStream(of: String.self, bufferingPolicy: .bufferingNewest(3))
        requests = stream.continuation
        scheduled = []
        defer {
            stream.continuation.finish()
            if workerID == id {
                workerID = nil
                requests = nil
                scheduled = []
            }
        }

        do {
            try await session.prepareTranslation()
            _ = try await session.translate("Hello.")
            guard !Task.isCancelled, workerID == id else { return }
            state = .ready
            for line in lines where line.translation == nil { enqueue(line.original) }
            for await text in stream.stream {
                guard !Task.isCancelled, workerID == id else { return }
                if lines.contains(where: { $0.original == text }) || draft == text {
                    let response = try await session.translate(text)
                    guard !Task.isCancelled, workerID == id else { return }
                    if cache.count >= 12 { cache.removeAll(keepingCapacity: true) }
                    cache[text] = response.targetText
                    for index in lines.indices where lines[index].original == text {
                        lines[index].translation = response.targetText
                    }
                }
                scheduled.remove(text)
            }
        } catch {
            if workerID == id, !Task.isCancelled {
                state = .failed
            }
        }
    }

    private func enqueue(_ text: String) {
        guard state == .ready, !text.isEmpty, cache[text] == nil, let requests,
              scheduled.insert(text).inserted
        else { return }
        switch requests.yield(text) {
        case .dropped(let dropped):
            scheduled.remove(dropped)
        case .terminated:
            scheduled.remove(text)
        default:
            break
        }
    }
}

/// Use a language pack that is actually installed for this translation strategy.
/// macOS may report a language pair installed for high fidelity only.
enum LocalTranslation {
    static func strategy(from: Locale.Language, to: Locale.Language) async -> TranslationSession.Strategy {
        if await LanguageAvailability(preferredStrategy: .lowLatency).status(from: from, to: to) == .installed { return .lowLatency }
        if await LanguageAvailability(preferredStrategy: .highFidelity).status(from: from, to: to) == .installed { return .highFidelity }
        return .lowLatency
    }
}
