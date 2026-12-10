import Foundation

enum ImportLimits {
    static let message = "超過匯入上限，請改選較小的檔案或資料夾。"
    struct LimitError: LocalizedError { var errorDescription: String? { ImportLimits.message } }
    static var exceeded: LimitError { LimitError() }

    static func bytes(_ url: URL, maxBytes: Int) throws -> Data {
        let attrs = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
        guard attrs.isRegularFile == true, attrs.isSymbolicLink != true else { throw CocoaError(.fileReadUnsupportedScheme) }
        guard let size = attrs.fileSize, size <= maxBytes else { throw exceeded }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: maxBytes + 1) ?? Data()
        guard data.count <= maxBytes else { throw exceeded }
        return data
    }
    static func text(_ url: URL, maxBytes: Int) throws -> String {
        let data = try bytes(url, maxBytes: maxBytes)
        guard let text = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadInapplicableStringEncoding) }
        return text
    }
}
