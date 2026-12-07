import AppKit
import Foundation

final class ClipboardManager: ObservableObject {
    @Published private(set) var items: [ClipboardItem] = []

    private let settings: SettingsStore
    private var timer: Timer?
    private var lastChangeCount: NSInteger = 0
    /// 自己写回剪贴板后，跳过一个轮询周期，避免把回填内容当成新历史。
    private var suppressCount: NSInteger = -1

    private let storeURL: URL
    private let imagesDir: URL

    init(settings: SettingsStore) {
        self.settings = settings
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FloatRecord", isDirectory: true)
        self.storeURL = support.appendingPathComponent("clipboard.json")
        self.imagesDir = support.appendingPathComponent("ClipboardImages", isDirectory: true)
        load()
    }

    func start() {
        try? FileManager.default.createDirectory(at: imagesDir, withIntermediateDirectories: true)
        lastChangeCount = NSPasteboard.general.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.poll()
        }
        if let timer { RunLoop.main.add(timer, forMode: .common) }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func poll() {
        let pasteboard = NSPasteboard.general
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        if count == suppressCount {
            suppressCount = -1
            return
        }

        if let image = pasteboard.readObjects(forClasses: [NSImage.self], options: nil)?.first as? NSImage {
            insertImage(image)
        } else if let text = pasteboard.string(forType: .string), !text.isEmpty {
            insertText(text)
        }
    }

    private func insertText(_ text: String) {
        let hash = FileHelpers.hash(text)
        guard items.first?.contentHash != hash else { return }
        let item = ClipboardItem(
            kind: .text,
            text: String(text.prefix(10_000)),
            createdAt: Date(),
            contentHash: hash
        )
        add(item)
    }

    private func insertImage(_ image: NSImage) {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return }
        let hash = FileHelpers.hash(png)
        guard items.first?.contentHash != hash else { return }

        let id = UUID().uuidString
        let imageURL = imagesDir.appendingPathComponent("\(id).png")
        let thumbURL = imagesDir.appendingPathComponent("\(id)-thumb.png")
        try? FileHelpers.atomicWrite(png, to: imageURL)
        if let thumbnail = Self.thumbnail(from: image) {
            try? FileHelpers.atomicWrite(thumbnail, to: thumbURL)
        }

        let item = ClipboardItem(
            kind: .image,
            imagePath: imageURL.path,
            thumbnailPath: thumbURL.path,
            createdAt: Date(),
            contentHash: hash
        )
        add(item)
    }

    private func add(_ item: ClipboardItem) {
        items.insert(item, at: 0)
        trim()
        persist()
    }

    private func trim() {
        while items.count > settings.historyLimit {
            let removed = items.removeLast()
            deleteFiles(for: removed)
        }
    }

    /// 单击历史项：写回剪贴板。图片优先还原为 NSImage，失败则退回纯文本。
    func copy(_ item: ClipboardItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch item.kind {
        case .text:
            if let text = item.text { pasteboard.setString(text, forType: .string) }
        case .image:
            if let path = item.imagePath, let image = NSImage(contentsOfFile: path) {
                pasteboard.writeObjects([image])
            } else if let text = item.text {
                pasteboard.setString(text, forType: .string)
            }
        }
        lastChangeCount = pasteboard.changeCount
        suppressCount = pasteboard.changeCount
    }

    func delete(_ item: ClipboardItem) {
        items.removeAll { $0.id == item.id }
        deleteFiles(for: item)
        persist()
    }

    func clearAll() {
        for item in items { deleteFiles(for: item) }
        items.removeAll()
        persist()
    }

    private func deleteFiles(for item: ClipboardItem) {
        let manager = FileManager.default
        if let path = item.imagePath { try? manager.removeItem(atPath: path) }
        if let path = item.thumbnailPath { try? manager.removeItem(atPath: path) }
    }

    private func load() {
        guard let data = try? Data(contentsOf: storeURL),
              let decoded = try? JSONDecoder().decode([ClipboardItem].self, from: data) else { return }
        items = Array(decoded.prefix(settings.historyLimit))
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? FileHelpers.atomicWrite(data, to: storeURL)
    }

    /// 缩略图最多 256px，避免列表常驻大图。
    private static func thumbnail(from image: NSImage) -> Data? {
        let target: CGFloat = 256
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, target / max(size.width, size.height))
        let newSize = NSSize(width: size.width * scale, height: size.height * scale)
        let result = NSImage(size: newSize)
        result.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: newSize), from: .zero, operation: .sourceOver, fraction: 1)
        result.unlockFocus()
        guard let tiff = result.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .png, properties: [:])
    }
}
