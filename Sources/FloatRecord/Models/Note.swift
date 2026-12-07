import Foundation

struct Note: Identifiable, Equatable {
    let id: UUID
    var url: URL
    var title: String
    var content: String
    var createdAt: Date
    var modifiedAt: Date

    init(
        id: UUID = UUID(),
        url: URL,
        title: String,
        content: String = "",
        createdAt: Date = Date(),
        modifiedAt: Date = Date()
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.content = content
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }
}
