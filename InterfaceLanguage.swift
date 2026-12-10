import Foundation

/// UI language never changes speech recognition, translation sessions or the reply prompt.
struct InterfaceCopy {
    static let preference = "interfaceLanguage"
    static let system = "system"
    let language: CaptionLanguage
    private let strings: Bundle?
    var locale: Locale { Locale(identifier: language.rawValue) }

    init(_ choice: String, preferred: [String] = Locale.preferredLanguages, resources: Bundle = .main) {
        language = CaptionLanguage(rawValue: choice) ?? preferred.lazy.compactMap { identifier -> CaptionLanguage? in
            let code = Locale(identifier: identifier).language.languageCode?.identifier
            return code == "zh" ? .traditionalChinese : code.flatMap(CaptionLanguage.init(rawValue:))
        }.first ?? .english
        let folder = language.rawValue + ".lproj"
        strings = resources.resourceURL.flatMap {
            Bundle(url: $0.appendingPathComponent(folder, isDirectory: true))
        }
    }

    static var current: Self { Self(UserDefaults.standard.string(forKey: preference) ?? system) }
    func callAsFunction(_ key: String) -> String {
        strings?.localizedString(forKey: key, value: key, table: "Localizable") ?? key
    }
    func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: self(key), locale: locale, arguments: arguments)
    }
    func confidence(_ confidence: ReplyConfidence) -> String {
        var reason = confidence.basis
        var extra = ""
        for (suffix, key) in [("・翻譯","翻譯"), ("・英文原文","英文原文")] where reason.hasSuffix(suffix) {
            reason.removeLast(suffix.count)
            extra = " · " + self(key)
        }
        return format("參考信心 %d/100 · %@", confidence.points, self(reason) + extra)
    }
}

enum ReferenceStatus {
    case empty, loading, ready(Int, [String]), tooLarge, failed
    func label(_ ui: InterfaceCopy) -> String {
        switch self {
        case .empty: return ""
        case .loading: return ui("讀取中")
        case .tooLarge: return ui(ImportLimits.message)
        case .failed: return ui("無法讀取資料夾")
        case .ready(let count, let unreadable):
            var result = count == 0 ? ui("找不到可讀文件") : ui.format("文件數 · %d", count)
            if !unreadable.isEmpty { result += " · " + ui.format("無法讀取 %@", unreadable.joined(separator: ", ")) }
            return result
        }
    }
}
