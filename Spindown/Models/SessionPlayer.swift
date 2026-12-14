import Foundation

struct SessionPlayer: Codable, Identifiable, Sendable {
    let id: String
    var sessionId: String
    var userId: String?
    var placeholderName: String?
    var seatPosition: Int?
    var seatPositionAtLeave: Int?
    var teamId: Int?

    // Game state
    var lifeTotal: Int
    var poisonCounters: Int
    var hasMonarch: Bool
    var hasInitiative: Bool

    // Timestamps
    var joinedAt: Date?
    var leftAt: Date?
    var firstViewedAt: Date?

    // Computed
    var isPlaceholder: Bool { userId == nil && placeholderName != nil }
    var displayName: String { placeholderName ?? "Unknown" }

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case userId = "user_id"
        case placeholderName = "placeholder_name"
        case seatPosition = "seat_position"
        case seatPositionAtLeave = "seat_position_at_leave"
        case teamId = "team_id"
        case lifeTotal = "life_total"
        case poisonCounters = "poison_counters"
        case hasMonarch = "has_monarch"
        case hasInitiative = "has_initiative"
        case joinedAt = "joined_at"
        case leftAt = "left_at"
        case firstViewedAt = "first_viewed_at"
    }
}
