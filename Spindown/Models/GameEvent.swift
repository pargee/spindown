import Foundation

enum GameEventType: String, Codable, Sendable {
    case lifeChange = "life_change"
    case poisonChange = "poison_change"
    case commanderDamage = "commander_damage"
    case monarchChange = "monarch_change"
    case initiativeChange = "initiative_change"
    case turnChange = "turn_change"
    case playerJoin = "player_join"
    case playerLeave = "player_leave"
    case gameStart = "game_start"
    case gameEnd = "game_end"
}

struct GameEvent: Codable, Identifiable, Sendable {
    let id: String
    var sessionId: String
    var sequence: Int
    var eventType: GameEventType
    var targetPlayerId: String?
    var performedById: String
    var payload: [String: String]?
    var isAggregated: Bool
    var aggregationCount: Int
    var createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case sequence
        case eventType = "event_type"
        case targetPlayerId = "target_player_id"
        case performedById = "performed_by_id"
        case payload
        case isAggregated = "is_aggregated"
        case aggregationCount = "aggregation_count"
        case createdAt = "created_at"
    }
}
