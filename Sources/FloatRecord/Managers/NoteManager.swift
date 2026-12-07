import Foundation

final class NoteManager: ObservableObject {
    @Published private(set) var notes: [Note] = []
    @Published var currentNote: Note? {
        didSet {
            if let url = currentNote?.url {
                settings.lastOpenedNoteURL = url
            }
        }
    }

    private let settings: SettingsStore
    private let debouncer = Debouncer()

    init(settings: SettingsStore) {
        self.settings = settings
    }

    /// 只确保目录存在，不重建列表（避免面板唤起时把正在编辑的内容覆盖掉）。
    func ensureDirectory() {
        let dir = settings.notesDirectoryURL
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    /// 启动或切换目录时以磁盘为准重建列表，容忍目录被外部删除。
    func reconcile() {
        let dir = settings.notesDirectoryURL
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let urls = (try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ))?.filter { $0.pathExtension.lowercased() == "md" }
            .sorted { lhs, rhs in
                let l = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let r = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return l > r
            } ?? []

        var rebuilt: [Note] = []
        for url in urls {
            let content = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            rebuilt.append(Note(
                url: url,
                title: Self.title(from: content, fallback: url.deletingPathExtension().lastPathComponent),
                content: content,
                createdAt: attrs?[.creationDate] as? Date ?? Date(),
                modifiedAt: attrs?[.modificationDate] as? Date ?? Date()
            ))
        }
        notes = rebuilt

        if let last = settings.lastOpenedNoteURL,
           let match = notes.first(where: { $0.url == last }) {
            currentNote = match
        } else if let first = notes.first {
            currentNote = first
        } else {
            createNote()
        }
    }

    func createNote() {
        let dir = settings.notesDirectoryURL
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = "Untitled-\(Self.timestamp()).md"
        let url = FileHelpers.uniqueURL(for: dir.appendingPathComponent(name))
        let note = Note(url: url, title: "Untitled", content: "# Untitled\n\n")
        try? FileHelpers.atomicWrite(Data(note.content.utf8), to: url)
        notes.append(note)
        currentNote = note
    }

    func deleteNote(_ note: Note) {
        try? FileManager.default.removeItem(at: note.url)
        notes.removeAll { $0.id == note.id }
        if currentNote?.id == note.id {
            currentNote = notes.first
            if currentNote == nil { createNote() }
        }
    }

    /// 在设置中显式改标题：重命名文件并同步正文首行。
    func setTitle(_ title: String, for note: Note) {
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
        let clean = FileHelpers.sanitizeFileName(title)
        let preferred = note.url.deletingLastPathComponent().appendingPathComponent("\(clean).md")
        let newURL = preferred == note.url ? preferred : FileHelpers.uniqueURL(for: preferred)

        if newURL != note.url {
            try? FileManager.default.moveItem(at: note.url, to: newURL)
        }

        var updated = notes[index]
        updated.url = newURL
        updated.title = clean
        var lines = updated.content.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if lines.isEmpty { lines = [""] }
        lines[0] = "# \(clean)"
        updated.content = lines.joined(separator: "\n")
        updated.modifiedAt = Date()
        try? FileHelpers.atomicWrite(Data(updated.content.utf8), to: newURL)

        notes[index] = updated
        if currentNote?.id == updated.id { currentNote = updated }
    }

    /// 编辑区内容变化：0.5s 防抖后原子落盘；若首个 # 标题变化则同步重命名文件。
    func updateContent(_ content: String) {
        guard let note = currentNote,
              notes.firstIndex(where: { $0.id == note.id }) != nil else { return }
        let noteID = note.id
        debouncer.schedule { [weak self] in
            guard let self,
                  let index = self.notes.firstIndex(where: { $0.id == noteID }) else { return }
            var updated = self.notes[index]
            updated.content = content

            let newTitle = Self.title(from: content, fallback: updated.title)
            if newTitle != updated.title {
                let clean = FileHelpers.sanitizeFileName(newTitle)
                let preferred = updated.url.deletingLastPathComponent().appendingPathComponent("\(clean).md")
                let newURL = preferred == updated.url ? preferred : FileHelpers.uniqueURL(for: preferred)
                if newURL != updated.url {
                    try? FileManager.default.moveItem(at: updated.url, to: newURL)
                    updated.url = newURL
                }
                updated.title = clean
            }

            updated.modifiedAt = Date()
            try? FileHelpers.atomicWrite(Data(updated.content.utf8), to: updated.url)
            self.notes[index] = updated
            if self.currentNote?.id == updated.id { self.currentNote = updated }
        }
    }

    private static func title(from content: String, fallback: String) -> String {
        for line in content.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("# ") {
                let candidate = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if !candidate.isEmpty { return candidate }
            }
        }
        return fallback
    }

    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}
