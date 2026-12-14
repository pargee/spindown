import Foundation

enum FriendshipStatus: String, Codable, Sendable {
    case pending
    case accepted
}

struct Friendship: Codable, Identifiable, Sendable {
    let id: String
    var userId: String
    var friendId: String
    var status: FriendshipStatus
    var createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case friendId = "friend_id"
        case status
        case createdAt = "created_at"
    }
}
