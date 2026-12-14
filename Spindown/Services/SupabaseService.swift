@preconcurrency import Supabase
import Foundation

@Observable
@MainActor
final class SupabaseService {
    static let shared = SupabaseService()
    let client: SupabaseClient
    private(set) var currentUserId: String?

    private init() {
        client = SupabaseClient(
            supabaseURL: URL(string: AppConstants.supabaseURL)!,
            supabaseKey: AppConstants.supabaseKey,
            options: .init(auth: .init(emitLocalSessionAsInitialSession: true))
        )
    }

    // MARK: - Auth

    func setCurrentUser(_ userId: String?) {
        currentUserId = userId?.lowercased()
    }

    // MARK: - Profiles

    func fetchProfile(userId: String) async throws -> Profile {
        try await client.from("profiles")
            .select()
            .eq("id", value: userId)
            .single()
            .execute()
            .value
    }

    func upsertProfile(_ profile: Profile) async throws {
        try await client.from("profiles")
            .upsert(profile)
            .execute()
    }

    func updateProfile(userId: String, username: String, displayName: String) async throws {
        struct ProfileUpdate: Encodable, Sendable {
            let username: String
            let display_name: String
        }
        try await client.from("profiles")
            .update(ProfileUpdate(username: username, display_name: displayName))
            .eq("id", value: userId)
            .execute()
    }

    func searchUsers(query: String, excludeUserId: String) async throws -> [Profile] {
        try await client.from("profiles")
            .select()
            .ilike("username", pattern: "%\(query)%")
            .neq("id", value: excludeUserId)
            .limit(10)
            .execute()
            .value
    }

    // MARK: - Game Sessions

    func fetchMySessions(userId: String) async throws -> [GameSession] {
        try await client.from("game_sessions")
            .select()
            .contains("participant_ids", value: [userId])
            .neq("status", value: "ended")
            .order("created_at", ascending: false)
            .execute()
            .value
    }

    func fetchEndedSessions(userId: String) async throws -> [GameSession] {
        try await client.from("game_sessions")
            .select()
            .contains("participant_ids", value: [userId])
            .eq("status", value: "ended")
            .order("ended_at", ascending: false)
            .limit(50)
            .execute()
            .value
    }

    func fetchSessionsForUsers(userIds: [String]) async throws -> [GameSession] {
        guard !userIds.isEmpty else { return [] }
        let orFilters = userIds.map { "participant_ids.cs.{\($0)}" }.joined(separator: ",")
        return try await client.from("game_sessions")
            .select()
            .or(orFilters)
            .neq("status", value: "ended")
            .order("created_at", ascending: false)
            .limit(20)
            .execute()
            .value
    }

    func fetchSession(sessionId: String) async throws -> GameSession {
        try await client.from("game_sessions")
            .select()
            .eq("id", value: sessionId)
            .single()
            .execute()
            .value
    }

    func fetchSessionByCode(_ code: String) async throws -> GameSession {
        try await client.from("game_sessions")
            .select()
            .eq("code", value: code)
            .eq("status", value: "waiting")
            .single()
            .execute()
            .value
    }

    func insertSession(_ session: GameSession) async throws {
        try await client.from("game_sessions")
            .insert(session)
            .execute()
    }

    func updateSession(sessionId: String, updates: [String: AnyJSON]) async throws {
        try await client.from("game_sessions")
            .update(updates)
            .eq("id", value: sessionId)
            .execute()
    }

    // MARK: - Session Players

    func fetchSessionPlayers(sessionId: String) async throws -> [SessionPlayer] {
        try await client.from("session_players")
            .select()
            .eq("session_id", value: sessionId)
            .execute()
            .value
    }

    func insertSessionPlayer(_ player: SessionPlayer) async throws {
        try await client.from("session_players")
            .insert(player)
            .execute()
    }

    // MARK: - Commander Damage

    func fetchCommanderDamage(sessionId: String) async throws -> [CommanderDamage] {
        try await client.from("commander_damage")
            .select()
            .eq("session_id", value: sessionId)
            .execute()
            .value
    }

    // MARK: - Game Events

    func fetchEvents(sessionId: String, limit: Int = 50) async throws -> [GameEvent] {
        try await client.from("game_events")
            .select()
            .eq("session_id", value: sessionId)
            .order("sequence", ascending: false)
            .limit(limit)
            .execute()
            .value
    }

    // MARK: - Friendships

    func fetchFriendships(userId: String) async throws -> [Friendship] {
        // Supabase PostgREST: or filter for userId or friendId
        try await client.from("friendships")
            .select()
            .or("user_id.eq.\(userId),friend_id.eq.\(userId)")
            .execute()
            .value
    }

    func insertFriendship(userId: String, friendId: String) async throws {
        struct NewFriendship: Encodable, Sendable {
            let user_id: String
            let friend_id: String
            let status: String
        }
        try await client.from("friendships")
            .insert(NewFriendship(user_id: userId, friend_id: friendId, status: "pending"))
            .execute()
    }

    func updateFriendshipStatus(friendshipId: String, status: String) async throws {
        struct StatusUpdate: Encodable, Sendable {
            let status: String
        }
        try await client.from("friendships")
            .update(StatusUpdate(status: status))
            .eq("id", value: friendshipId)
            .execute()
    }

    func deleteFriendship(friendshipId: String) async throws {
        try await client.from("friendships")
            .delete()
            .eq("id", value: friendshipId)
            .execute()
    }

    // MARK: - RPCs

    func rpc(_ name: String, params: some Encodable & Sendable) async throws {
        try await client.rpc(name, params: params).execute()
    }

    func rpc<T: Decodable>(_ name: String, params: some Encodable & Sendable) async throws -> T {
        try await client.rpc(name, params: params).execute().value
    }

    // Typed RPC wrappers

    struct LifeDeltaParams: Encodable, Sendable {
        let session_id: String
        let player_id: String
        let delta: Int
    }

    func applyLifeDelta(sessionId: String, playerId: String, delta: Int) async throws -> Int {
        try await rpc("apply_life_delta", params: LifeDeltaParams(
            session_id: sessionId, player_id: playerId, delta: delta
        ))
    }

    func applyPoisonDelta(sessionId: String, playerId: String, delta: Int) async throws -> Int {
        try await rpc("apply_poison_delta", params: LifeDeltaParams(
            session_id: sessionId, player_id: playerId, delta: delta
        ))
    }

    struct CommanderDeltaParams: Encodable, Sendable {
        let session_id: String
        let receiver_id: String
        let dealer_id: String
        let delta: Int
    }

    func applyCommanderDelta(sessionId: String, receiverId: String, dealerId: String, delta: Int) async throws -> Int {
        try await rpc("apply_commander_delta", params: CommanderDeltaParams(
            session_id: sessionId, receiver_id: receiverId, dealer_id: dealerId, delta: delta
        ))
    }

    struct SessionSeatParams: Encodable, Sendable {
        let session_id: String
        let seat: Int
    }

    func claimSeat(sessionId: String, seat: Int) async throws -> Bool {
        try await rpc("claim_seat", params: SessionSeatParams(
            session_id: sessionId, seat: seat
        ))
    }

    struct MovePlayerParams: Encodable, Sendable {
        let session_id: String
        let target_user_id: String
        let destination: Int?
    }

    func movePlayer(sessionId: String, targetUserId: String, destination: Int?) async throws -> Bool {
        try await rpc("move_player", params: MovePlayerParams(
            session_id: sessionId, target_user_id: targetUserId, destination: destination
        ))
    }

    func cycleTeamAssignment(sessionId: String, seat: Int) async throws -> Int? {
        try await rpc("cycle_team_assignment", params: SessionSeatParams(
            session_id: sessionId, seat: seat
        ))
    }

    struct SessionIdParams: Encodable, Sendable {
        let session_id: String
    }

    func startGame(sessionId: String) async throws {
        try await rpc("start_game", params: SessionIdParams(session_id: sessionId))
    }

    struct MonarchParams: Encodable, Sendable {
        let session_id: String
        let new_holder_id: String?
    }

    func setMonarch(sessionId: String, newHolderId: String?) async throws {
        try await rpc("set_monarch", params: MonarchParams(
            session_id: sessionId, new_holder_id: newHolderId
        ))
    }

    func setInitiative(sessionId: String, newHolderId: String?) async throws {
        try await rpc("set_initiative", params: MonarchParams(
            session_id: sessionId, new_holder_id: newHolderId
        ))
    }

    struct AddPlaceholderParams: Encodable, Sendable {
        let session_id: String
        let seat_position: Int?
        let name: String?
    }

    struct PlaceholderResult: Decodable, Sendable {
        let id: String
        let placeholderName: String
        let seatPosition: Int

        enum CodingKeys: String, CodingKey {
            case id
            case placeholderName = "placeholder_name"
            case seatPosition = "seat_position"
        }
    }

    func addPlaceholder(sessionId: String, seatPosition: Int? = nil, name: String? = nil) async throws -> PlaceholderResult {
        try await rpc("add_placeholder", params: AddPlaceholderParams(
            session_id: sessionId, seat_position: seatPosition, name: name
        ))
    }

    struct RemovePlaceholderParams: Encodable, Sendable {
        let session_id: String
        let player_id: String
    }

    func removePlaceholder(sessionId: String, playerId: String) async throws -> Bool {
        try await rpc("remove_placeholder", params: RemovePlaceholderParams(
            session_id: sessionId, player_id: playerId
        ))
    }

    func fillEmptySeats(sessionId: String) async throws -> [PlaceholderResult] {
        try await rpc("fill_empty_seats", params: SessionIdParams(session_id: sessionId))
    }

    func transferHost(sessionId: String) async throws -> String? {
        try await rpc("transfer_host", params: SessionIdParams(session_id: sessionId))
    }

    struct RewindParams: Encodable, Sendable {
        let session_id: String
        let snapshot: String  // JSON string
        let delete_after_sequence: Int
        let restore_session_status: Bool
    }

    struct UndoParams: Encodable, Sendable {
        let p_session_id: String
        let p_target_sequence: Int
    }

    func undoToEvent(sessionId: String, targetSequence: Int) async throws {
        try await rpc("undo_to_event", params: UndoParams(
            p_session_id: sessionId, p_target_sequence: targetSequence
        ))
    }

    struct InsertEventParams: Encodable, Sendable {
        let session_id: String
        let event_type: String
        let target_player_id: String?
        let performed_by_id: String
        let payload: [String: String]?
    }

    func insertGameEvent(sessionId: String, eventType: String, targetPlayerId: String? = nil, payload: [String: String]? = nil) async throws {
        guard let userId = currentUserId else { throw ServiceError.notAuthenticated }
        try await client.from("game_events")
            .insert(InsertEventParams(
                session_id: sessionId,
                event_type: eventType,
                target_player_id: targetPlayerId,
                performed_by_id: userId,
                payload: payload
            ))
            .execute()
    }

    func rewindToSnapshot(sessionId: String, snapshot: [String: Any], deleteAfterSequence: Int, restoreSessionStatus: Bool = false) async throws {
        let snapshotData = try JSONSerialization.data(withJSONObject: snapshot)
        let snapshotJSON = String(data: snapshotData, encoding: .utf8) ?? "{}"
        try await rpc("rewind_to_snapshot", params: RewindParams(
            session_id: sessionId,
            snapshot: snapshotJSON,
            delete_after_sequence: deleteAfterSequence,
            restore_session_status: restoreSessionStatus
        ))
    }

    struct JoinByCodeParams: Encodable, Sendable {
        let code: String
    }

    struct JoinResult: Decodable, Sendable {
        let sessionId: String
        let playerId: String

        enum CodingKeys: String, CodingKey {
            case sessionId = "session_id"
            case playerId = "player_id"
        }
    }

    func joinSessionByCode(_ code: String) async throws -> JoinResult {
        try await rpc("join_session_by_code", params: JoinByCodeParams(code: code))
    }

    func joinSession(sessionId: String) async throws -> JoinResult {
        try await rpc("join_session", params: SessionIdParams(session_id: sessionId))
    }

    struct LeaveResult: Decodable, Sendable {
        let action: String
        let newHostId: String?

        enum CodingKeys: String, CodingKey {
            case action
            case newHostId = "new_host_id"
        }
    }

    func leaveSession(sessionId: String) async throws -> LeaveResult {
        try await rpc("leave_session", params: SessionIdParams(session_id: sessionId))
    }

    struct SendFriendRequestParams: Encodable, Sendable {
        let friend_id: String
    }

    struct FriendRequestResult: Decodable, Sendable {
        let action: String
    }

    func sendFriendRequest(friendId: String) async throws -> FriendRequestResult {
        try await rpc("send_friend_request", params: SendFriendRequestParams(friend_id: friendId))
    }

    // MARK: - Realtime Channels

    func sessionChannel(_ sessionId: String) -> RealtimeChannelV2 {
        client.realtimeV2.channel("session:\(sessionId)")
    }

    func broadcastChannel(_ sessionId: String) -> RealtimeChannelV2 {
        client.realtimeV2.channel("broadcast:\(sessionId)")
    }

    func presenceChannel(_ sessionId: String) -> RealtimeChannelV2 {
        client.realtimeV2.channel("presence:\(sessionId)")
    }

    func gamePresenceChannel(_ sessionId: String) -> RealtimeChannelV2 {
        client.realtimeV2.channel("game-presence:\(sessionId)")
    }
}

// MARK: - Errors

enum ServiceError: LocalizedError {
    case notAuthenticated
    case unexpectedResult
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .notAuthenticated: return "Not authenticated"
        case .unexpectedResult: return "Unexpected server response"
        case .serverError(let msg): return msg
        }
    }
}
