import Foundation

struct CommanderDamage: Codable, Identifiable, Sendable {
    let id: String
    var sessionId: String
    var receiverId: String
    var dealerId: String
    var damage: Int

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case receiverId = "receiver_id"
        case dealerId = "dealer_id"
        case damage
    }
}
