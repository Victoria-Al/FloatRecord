import Foundation

enum FileHelpers {
    /// 先写临时文件再原子替换，避免崩溃时留下半个文件。
    static func atomicWrite(_ data: Data, to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let temp = dir.appendingPathComponent(".\(url.lastPathComponent).\(UUID().uuidString).tmp")
        defer { try? FileManager.default.removeItem(at: temp) }
        try data.write(to: temp, options: .atomic)

        if FileManager.default.fileExists(atPath: url.path) {
            _ = try FileManager.default.replaceItemAt(url, withItemAt: temp, backupItemName: nil, options: [])
        } else {
            try FileManager.default.moveItem(at: temp, to: url)
        }
    }

    /// FNV-1a 64 位，纯标准库，用于剪贴板内容去重。
    static func hash(_ data: Data) -> String {
        var value: UInt64 = 1_469_598_103_934_665_603_7
        for byte in data {
            value ^= UInt64(byte)
            value = value &* 1_099_511_628_211
        }
        return String(format: "%016llx", value)
    }

    static func hash(_ string: String) -> String {
        hash(Data(string.utf8))
    }

    /// 文件名清洗：去掉路径分隔符与控制字符，压缩空白。
    static func sanitizeFileName(_ name: String) -> String {
        var result = ""
        for ch in name {
            if ch == "/" || ch == ":" || ch == "\\" || ch == "\0" || ch.unicodeScalars.contains(where: { $0.value < 0x20 }) {
                result.append("-")
            } else {
                result.append(ch)
            }
        }
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        result = result.replacingOccurrences(of: "  ", with: " ")
        return result.isEmpty ? "Untitled" : result
    }

    /// 处理同名冲突：返回 url，若已存在则追加 -2、-3 …
    static func uniqueURL(for preferred: URL) -> URL {
        let dir = preferred.deletingLastPathComponent()
        let base = (preferred.deletingPathExtension().lastPathComponent as NSString).deletingPathExtension
        let ext = preferred.pathExtension
        var candidate = preferred
        var index = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = dir.appendingPathComponent("\(base)-\(index).\(ext)")
            index += 1
        }
        return candidate
    }
}
