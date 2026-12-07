import Foundation

struct ClipboardItem: Codable, Identifiable, Equatable {
    var id: UUID
    var kind: Kind
    var text: String?
    var imagePath: String?
    var thumbnailPath: String?
    var createdAt: Date
    var contentHash: String

    enum Kind: String, Codable {
        case text
        case image
    }

    init(
        id: UUID = UUID(),
        kind: Kind,
        text: String? = nil,
        imagePath: String? = nil,
        thumbnailPath: String? = nil,
        createdAt: Date = Date(),
        contentHash: String
    ) {
        self.id = id
        self.kind = kind
        self.text = text
        self.imagePath = imagePath
        self.thumbnailPath = thumbnailPath
        self.createdAt = createdAt
        self.contentHash = contentHash
    }

    var preview: String {
        switch kind {
        case .text:
            return (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        case .image:
            return "图片"
        }
    }
}
