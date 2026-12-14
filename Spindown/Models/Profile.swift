import Foundation

struct Profile: Codable, Identifiable, Sendable {
    let id: String
    var username: String?
    var displayName: String?
    var avatarUrl: String?
    var createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case username
        case displayName = "display_name"
        case avatarUrl = "avatar_url"
        case createdAt = "created_at"
    }
}
