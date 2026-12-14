import SwiftUI
@preconcurrency import Supabase

@Observable
@MainActor
final class LobbyVM {
    let sessionId: String

    private(set) var session: GameSession?
    private(set) var players: [SessionPlayer] = []
    private(set) var isLoading = true
    private(set) var error: String?
    private(set) var onlineUserIds: Set<String> = []

    private let supabase = SupabaseService.shared
    private var realtimeChannel: RealtimeChannelV2?
    private var presenceChannel: RealtimeChannelV2?
    private var observeTasks: [Task<Void, Never>] = []
    private var profileCache: [String: Profile] = [:]
    #if DEBUG
    private var isDemo = false
    #endif

    struct LobbyPresence: Codable {
        let userId: String
    }

    var format: GameFormat? {
        guard let formatId = session?.formatId,
              let fid = FormatId(rawValue: formatId)
        else { return nil }
        return FORMATS[fid]
    }

    var isHost: Bool {
        session?.hostId == supabase.currentUserId
    }

    var seatedPlayers: [SessionPlayer] {
        players.filter { $0.seatPosition != nil && $0.leftAt == nil }
            .sorted { ($0.seatPosition ?? 0) < ($1.seatPosition ?? 0) }
    }

    var lobbyPlayers: [SessionPlayer] {
        players.filter { $0.seatPosition == nil && $0.leftAt == nil }
    }

    var maxSeats: Int { session?.playerCount ?? 4 }

    var occupiedSeats: Set<Int> {
        Set(seatedPlayers.compactMap { $0.seatPosition })
    }

    var availableSeats: [Int] {
        (0..<maxSeats).filter { !occupiedSeats.contains($0) }
    }

    var canStartGame: Bool {
        seatedPlayers.count >= 2 && isHost
        && seatedPlayers.contains(where: { $0.userId == supabase.currentUserId })
    }

    func isOnline(_ player: SessionPlayer) -> Bool {
        guard !player.isPlaceholder, let userId = player.userId else { return false }
        return onlineUserIds.contains(userId)
    }

    init(sessionId: String) {
        self.sessionId = sessionId
    }

    #if DEBUG
    init(
        demoSession: GameSession,
        players: [SessionPlayer],
        profiles: [String: Profile],
        onlineUserIds: Set<String>
    ) {
        self.sessionId = demoSession.id
        self.session = demoSession
        self.players = players
        self.profileCache = profiles
        self.onlineUserIds = onlineUserIds
        self.isLoading = false
        self.isDemo = true
    }
    #endif

    func startObserving() {
        #if DEBUG
        if isDemo { return }
        #endif
        // Initial fetch
        Task {
            print("[LobbyVM] startObserving — fetching session + players…")
            let t0 = CFAbsoluteTimeGetCurrent()
            do {
                session = try await supabase.fetchSession(sessionId: sessionId)
                players = try await supabase.fetchSessionPlayers(sessionId: sessionId)
                let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
                print("[LobbyVM] initial fetch done — \(players.count) players in \(ms)ms")
                isLoading = false
            } catch {
                let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
                print("[LobbyVM] initial fetch FAILED in \(ms)ms: \(error)")
                self.error = error.localizedDescription
                isLoading = false
            }
        }

        // Realtime subscription
        let channel = supabase.client.realtimeV2.channel("lobby:\(sessionId)")
        realtimeChannel = channel

        let sid = sessionId
        let supa = supabase

        Task {
            let sessionChanges = await channel.postgresChange(
                AnyAction.self, schema: "public", table: "game_sessions",
                filter: "id=eq.\(sid)"
            )
            let playerChanges = await channel.postgresChange(
                AnyAction.self, schema: "public", table: "session_players",
                filter: "session_id=eq.\(sid)"
            )
            await channel.subscribe()
            print("[LobbyVM] realtime channel subscribed")

            observeTasks.append(Task {
                for await _ in sessionChanges {
                    print("[LobbyVM] realtime event: game_sessions")
                    do {
                        let s = try await supa.fetchSession(sessionId: sid)
                        await MainActor.run { self.session = s }
                    } catch {}
                }
            })
            observeTasks.append(Task {
                for await _ in playerChanges {
                    print("[LobbyVM] realtime event: session_players")
                    do {
                        let p = try await supa.fetchSessionPlayers(sessionId: sid)
                        await MainActor.run { self.players = p }
                    } catch {}
                }
            })
        }

        // Presence channel
        let pChannel = supabase.presenceChannel(sessionId)
        presenceChannel = pChannel
        let presenceStream = pChannel.presenceChange()
        Task {
            await pChannel.subscribe()
            if let uid = supabase.currentUserId {
                try? await pChannel.track(LobbyPresence(userId: uid))
            }
            print("[LobbyVM] presence channel subscribed")
            observeTasks.append(Task {
                for await action in presenceStream {
                    var updated = self.onlineUserIds
                    for (_, presence) in action.joins {
                        if let p = try? presence.decodeState(as: LobbyPresence.self) {
                            updated.insert(p.userId)
                        }
                    }
                    for (_, presence) in action.leaves {
                        if let p = try? presence.decodeState(as: LobbyPresence.self) {
                            updated.remove(p.userId)
                        }
                    }
                    self.onlineUserIds = updated
                }
            })
        }
    }

    func stopObserving() {
        observeTasks.forEach { $0.cancel() }
        observeTasks.removeAll()
        if let channel = realtimeChannel {
            Task { await supabase.client.realtimeV2.removeChannel(channel) }
        }
        realtimeChannel = nil
        if let pChannel = presenceChannel {
            Task {
                await pChannel.untrack()
                await supabase.client.realtimeV2.removeChannel(pChannel)
            }
        }
        presenceChannel = nil
        onlineUserIds = []
    }

    func refreshPlayers() async {
        let t0 = CFAbsoluteTimeGetCurrent()
        print("[LobbyVM] refreshPlayers start")
        do {
            players = try await supabase.fetchSessionPlayers(sessionId: sessionId)
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] refreshPlayers done — \(players.count) players in \(ms)ms")
        } catch {
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] refreshPlayers error in \(ms)ms: \(error)")
        }
    }

    // MARK: - Actions

    func claimSeat(_ seat: Int) async {
        error = nil
        if isHost, seatedPlayers.contains(where: { $0.userId == supabase.currentUserId }) {
            await addPlaceholder(seat: seat)
            return
        }

        // Optimistic: move current user to seat
        let snapshot = players
        if let uid = supabase.currentUserId,
           let idx = players.firstIndex(where: { $0.userId == uid }) {
            players[idx].seatPosition = seat
        }

        print("[LobbyVM] claimSeat(\(seat)) start")
        let t0 = CFAbsoluteTimeGetCurrent()
        do {
            let success = try await supabase.claimSeat(sessionId: sessionId, seat: seat)
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] claimSeat RPC done in \(ms)ms — success=\(success)")
            if !success {
                players = snapshot // revert
                error = "Seat already taken"
            }
        } catch {
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] claimSeat FAILED in \(ms)ms: \(error)")
            players = snapshot // revert
            self.error = error.localizedDescription
        }
        Task { await refreshPlayers() }
    }

    func movePlayer(userId: String, to destination: Int?) async {
        // Optimistic: update target player's seat
        let snapshot = players
        if let idx = players.firstIndex(where: { $0.userId == userId }) {
            players[idx].seatPosition = destination
        }

        print("[LobbyVM] movePlayer(\(userId), to: \(String(describing: destination))) start")
        let t0 = CFAbsoluteTimeGetCurrent()
        do {
            let success = try await supabase.movePlayer(
                sessionId: sessionId, targetUserId: userId, destination: destination
            )
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] movePlayer RPC done in \(ms)ms — success=\(success)")
            if !success {
                players = snapshot // revert
                error = destination == nil ? "Player not found" : "Seat already taken"
            }
        } catch {
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] movePlayer FAILED in \(ms)ms: \(error)")
            players = snapshot // revert
            self.error = error.localizedDescription
        }
        Task { await refreshPlayers() }
    }

    func cycleTeam(seat: Int) async {
        print("[LobbyVM] cycleTeam(seat: \(seat)) start")
        let t0 = CFAbsoluteTimeGetCurrent()
        do {
            let newTeamId = try await supabase.cycleTeamAssignment(sessionId: sessionId, seat: seat)
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] cycleTeam RPC done in \(ms)ms — newTeamId=\(String(describing: newTeamId))")
            // Optimistic: apply returned team ID
            if let idx = players.firstIndex(where: { $0.seatPosition == seat && $0.leftAt == nil }) {
                players[idx].teamId = newTeamId
            }
        } catch {
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] cycleTeam FAILED in \(ms)ms: \(error)")
            self.error = error.localizedDescription
        }
        Task { await refreshPlayers() }
    }

    func addPlaceholder(seat: Int? = nil) async {
        error = nil
        print("[LobbyVM] addPlaceholder(seat: \(String(describing: seat))) start")
        let t0 = CFAbsoluteTimeGetCurrent()
        do {
            let result = try await supabase.addPlaceholder(sessionId: sessionId, seatPosition: seat)
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] addPlaceholder RPC done in \(ms)ms — id=\(result.id) name=\(result.placeholderName)")
            // Optimistic: append constructed player immediately
            let startingLife = format?.defaultLife ?? 40
            let newPlayer = SessionPlayer(
                id: result.id,
                sessionId: sessionId,
                userId: nil,
                placeholderName: result.placeholderName,
                seatPosition: result.seatPosition,
                seatPositionAtLeave: nil,
                teamId: nil,
                lifeTotal: startingLife,
                poisonCounters: 0,
                hasMonarch: false,
                hasInitiative: false,
                joinedAt: Date(),
                leftAt: nil,
                firstViewedAt: nil
            )
            players.append(newPlayer)
        } catch {
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] addPlaceholder FAILED in \(ms)ms: \(error)")
            self.error = error.localizedDescription
        }
        Task { await refreshPlayers() }
    }

    func removePlaceholder(_ playerId: String) async {
        // Optimistic: remove from local array
        let snapshot = players
        players.removeAll { $0.id == playerId }

        print("[LobbyVM] removePlaceholder(\(playerId)) start")
        let t0 = CFAbsoluteTimeGetCurrent()
        do {
            let success = try await supabase.removePlaceholder(sessionId: sessionId, playerId: playerId)
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] removePlaceholder RPC done in \(ms)ms — success=\(success)")
            if !success {
                players = snapshot // revert
            }
        } catch {
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] removePlaceholder FAILED in \(ms)ms: \(error)")
            players = snapshot // revert
            self.error = error.localizedDescription
        }
        Task { await refreshPlayers() }
    }

    func fillEmptySeats() async {
        print("[LobbyVM] fillEmptySeats start")
        let t0 = CFAbsoluteTimeGetCurrent()
        do {
            let results = try await supabase.fillEmptySeats(sessionId: sessionId)
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] fillEmptySeats RPC done in \(ms)ms — \(results.count) placeholders")
            // Optimistic: append constructed players for each result
            let startingLife = format?.defaultLife ?? 40
            for result in results {
                let newPlayer = SessionPlayer(
                    id: result.id,
                    sessionId: sessionId,
                    userId: nil,
                    placeholderName: result.placeholderName,
                    seatPosition: result.seatPosition,
                    seatPositionAtLeave: nil,
                    teamId: nil,
                    lifeTotal: startingLife,
                    poisonCounters: 0,
                    hasMonarch: false,
                    hasInitiative: false,
                    joinedAt: Date(),
                    leftAt: nil,
                    firstViewedAt: nil
                )
                players.append(newPlayer)
            }
        } catch {
            let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
            print("[LobbyVM] fillEmptySeats FAILED in \(ms)ms: \(error)")
            self.error = error.localizedDescription
        }
        Task { await refreshPlayers() }
    }

    func leaveSession() async -> Bool {
        do {
            let result = try await supabase.leaveSession(sessionId: sessionId)
            print("[LobbyVM] leaveSession — action=\(result.action)")
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func startGame() async -> Bool {
        do {
            try await supabase.startGame(sessionId: sessionId)
            HapticService.shared.success()
            return true
        } catch {
            self.error = error.localizedDescription
            HapticService.shared.error()
            return false
        }
    }

    func playerDisplayName(_ player: SessionPlayer) -> String {
        if player.isPlaceholder {
            return player.placeholderName ?? "?"
        }
        guard let userId = player.userId else { return "Player" }
        if let cached = profileCache[userId] {
            return cached.displayName ?? cached.username ?? "Player"
        }
        // Fetch async and cache
        Task {
            if let profile = try? await supabase.fetchProfile(userId: userId) {
                profileCache[userId] = profile
            }
        }
        return "Player"
    }
}
