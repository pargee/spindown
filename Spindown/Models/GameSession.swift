import Foundation

enum SessionStatus: String, Codable, Sendable {
    case waiting
    case active
    case ended
}

struct GameSession: Codable, Identifiable, Sendable {
    let id: String
    var hostId: String
    var code: String
    var formatId: String
    var playerCount: Int
    var status: SessionStatus
    var winnerId: String?
    var isDraw: Bool

    // Custom format overrides
    var customStartingLife: Int?
    var customCommanderDamage: Bool?
    var customPoison: Bool?
    var customTeamBased: Bool?

    // Participant IDs (array in Postgres)
    var participantIds: [String]

    // Timestamps
    var createdAt: Date?
    var startedAt: Date?
    var endedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case hostId = "host_id"
        case code
        case formatId = "format_id"
        case playerCount = "player_count"
        case status
        case winnerId = "winner_id"
        case isDraw = "is_draw"
        case customStartingLife = "custom_starting_life"
        case customCommanderDamage = "custom_commander_damage"
        case customPoison = "custom_poison"
        case customTeamBased = "custom_team_based"
        case participantIds = "participant_ids"
        case createdAt = "created_at"
        case startedAt = "started_at"
        case endedAt = "ended_at"
    }
}
