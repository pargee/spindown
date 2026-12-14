import SwiftUI
@preconcurrency import Supabase

@Observable
@MainActor
final class GameBoardVM {
    let sessionId: String

    private(set) var session: GameSession?
    private(set) var players: [SessionPlayer] = []
    private(set) var commanderDamage: [CommanderDamage] = []
    private(set) var events: [GameEvent] = []
    private(set) var isLoading = true
    private(set) var error: String?
    private(set) var onlineUserIds: Set<String> = []

    // Optimistic deltas: key = "playerId:type" or "playerId:commander:dealerId"
    var optimisticDeltas: [String: Int] = [:]

    // Remote optimistic deltas from other clients (via broadcast)
    var remoteOptimisticDeltas: [String: Int] = [:]

    // Pulse triggers for animations
    var pulseTriggers: [String: PulseInfo] = [:]

    private let supabase = SupabaseService.shared
    private var realtimeChannel: RealtimeChannelV2?
    private var broadcastChannel: RealtimeChannelV2?
    private var presenceChannel: RealtimeChannelV2?
    private let senderId = UUID().uuidString
    private var observeTasks: [Task<Void, Never>] = []
    private(set) var buffer: AggregationBuffer!
    private var profileCache: [String: Profile] = [:]
    #if DEBUG
    private var isDemo = false
    #endif

    struct PulseInfo {
        let direction: PulseDirection
        let intensity: PulseIntensity
        let timestamp: Date
    }
    enum PulseDirection { case positive, negative }
    enum PulseIntensity { case light, heavy }

    struct BroadcastDelta: Codable, Sendable {
        let playerId: String
        let type: String
        let delta: Int
        let dealerId: String?
        let senderId: String
    }

    struct GamePresence: Codable {
        let userId: String
    }

    var format: GameFormat? {
        guard let fid = session?.formatId, let id = FormatId(rawValue: fid) else { return nil }
        return FORMATS[id]
    }

    var seatedPlayers: [SessionPlayer] {
        players.filter { $0.seatPosition != nil && $0.leftAt == nil }
            .sorted { ($0.seatPosition ?? 0) < ($1.seatPosition ?? 0) }
    }

    var currentPlayer: SessionPlayer? {
        players.first { $0.userId == supabase.currentUserId && $0.leftAt == nil }
    }

    var isHost: Bool { session?.hostId == supabase.currentUserId }
    var hasEnded: Bool { session?.status == .ended }

    init(sessionId: String) {
        self.sessionId = sessionId
        self.buffer = AggregationBuffer(onFlush: { [weak self] payload in
            await self?.handleFlush(payload)
        })
    }

    #if DEBUG
    init(
        demoSession: GameSession,
        players: [SessionPlayer],
        commanderDamage: [CommanderDamage],
        profiles: [String: Profile],
        onlineUserIds: Set<String>
    ) {
        self.sessionId = demoSession.id
        self.session = demoSession
        self.players = players
        self.commanderDamage = commanderDamage
        self.profileCache = profiles
        self.onlineUserIds = onlineUserIds
        self.isLoading = false
        self.isDemo = true
        self.buffer = AggregationBuffer(onFlush: { _ in })
    }
    #endif

    // MARK: - Observing

    func startObserving() {
        #if DEBUG
        if isDemo { return }
        #endif
        // Initial fetch
        Task {
            print("[GameBoardVM] startObserving — fetching session + players…")
            let t0 = CFAbsoluteTimeGetCurrent()
            do {
                session = try await supabase.fetchSession(sessionId: sessionId)
                players = try await supabase.fetchSessionPlayers(sessionId: sessionId)
                commanderDamage = try await supabase.fetchCommanderDamage(sessionId: sessionId)
                let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
                print("[GameBoardVM] initial fetch done — \(players.count) players, \(commanderDamage.count) cd rows in \(ms)ms")
            } catch {
                let ms = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
                print("[GameBoardVM] initial fetch FAILED in \(ms)ms: \(error)")
                self.error = error.localizedDescription
            }
            do {
                events = try await supabase.fetchEvents(sessionId: sessionId)
                print("[GameBoardVM] fetched \(events.count) events")
            } catch {
                print("[GameBoardVM] fetchEvents error: \(error)")
            }
            isLoading = false
        }

        // Broadcast channel for instant cross-device sync
        let bc = supabase.broadcastChannel(sessionId)
        broadcastChannel = bc
        let mySenderId = senderId
        observeTasks.append(Task {
            let deltaStream = bc.broadcastStream(event: "delta")
            await bc.subscribe()
            print("[GameBoardVM] broadcast channel subscribed")
            for await message in deltaStream {
                guard let payload = message["payload"] else { continue }
                do {
                    let d = try payload.decode(as: BroadcastDelta.self)
                    guard d.senderId != mySenderId else { continue }
                    let key: String
                    if d.type == "commander", let dealerId = d.dealerId {
                        key = "\(d.playerId):commander:\(dealerId)"
                    } else {
                        key = "\(d.playerId):\(d.type)"
                    }
                    self.remoteOptimisticDeltas[key, default: 0] += d.delta
                } catch {
                    print("[GameBoardVM] broadcast decode error: \(error)")
                }
            }
        })

        // Realtime subscription
        let channel = supabase.client.realtimeV2.channel("game:\(sessionId)")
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
            let cdChanges = await channel.postgresChange(
                AnyAction.self, schema: "public", table: "commander_damage",
                filter: "session_id=eq.\(sid)"
            )
            let eventChanges = await channel.postgresChange(
                AnyAction.self, schema: "public", table: "game_events",
                filter: "session_id=eq.\(sid)"
            )
            await channel.subscribe()
            print("[GameBoardVM] realtime channel subscribed for session \(sid)")

            observeTasks.append(Task {
                for await _ in sessionChanges {
                    print("[GameBoardVM] realtime: game_sessions change")
                    do {
                        let s = try await supa.fetchSession(sessionId: sid)
                        await MainActor.run { self.session = s }
                    } catch {
                        print("[GameBoardVM] realtime: game_sessions re-fetch error: \(error)")
                    }
                }
            })
            observeTasks.append(Task {
                for await _ in playerChanges {
                    print("[GameBoardVM] realtime: session_players change")
                    do {
                        let p = try await supa.fetchSessionPlayers(sessionId: sid)
                        await MainActor.run {
                            self.players = p
                            // Clear remote optimistic deltas — DB now reflects confirmed values
                            self.remoteOptimisticDeltas.removeAll()
                            print("[GameBoardVM] realtime: updated \(p.count) players — life totals: \(p.map { "\($0.id.prefix(4))=\($0.lifeTotal)" }.joined(separator: ", "))")
                        }
                    } catch {
                        print("[GameBoardVM] realtime: session_players re-fetch error: \(error)")
                    }
                }
            })
            observeTasks.append(Task {
                for await _ in cdChanges {
                    print("[GameBoardVM] realtime: commander_damage change")
                    do {
                        let cd = try await supa.fetchCommanderDamage(sessionId: sid)
                        await MainActor.run {
                            self.commanderDamage = cd
                            // Clear commander remote deltas on DB update
                            self.remoteOptimisticDeltas = self.remoteOptimisticDeltas.filter { !$0.key.contains(":commander:") }
                        }
                    } catch {
                        print("[GameBoardVM] realtime: commander_damage re-fetch error: \(error)")
                    }
                }
            })
            observeTasks.append(Task {
                for await _ in eventChanges {
                    print("[GameBoardVM] realtime: game_events change")
                    do {
                        let ev = try await supa.fetchEvents(sessionId: sid)
                        await MainActor.run {
                            self.events = ev
                            print("[GameBoardVM] realtime: updated \(ev.count) events")
                        }
                    } catch {
                        print("[GameBoardVM] realtime: game_events re-fetch error: \(error)")
                    }
                }
            })
        }

        // Presence channel
        let pChannel = supabase.gamePresenceChannel(sessionId)
        presenceChannel = pChannel
        let presenceStream = pChannel.presenceChange()
        Task {
            await pChannel.subscribe()
            if let uid = supabase.currentUserId {
                try? await pChannel.track(GamePresence(userId: uid))
            }
            print("[GameBoardVM] presence channel subscribed")
            observeTasks.append(Task {
                for await action in presenceStream {
                    var updated = self.onlineUserIds
                    for (_, presence) in action.joins {
                        if let p = try? presence.decodeState(as: GamePresence.self) {
                            updated.insert(p.userId)
                        }
                    }
                    for (_, presence) in action.leaves {
                        if let p = try? presence.decodeState(as: GamePresence.self) {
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
        if let bc = broadcastChannel {
            Task { await supabase.client.realtimeV2.removeChannel(bc) }
        }
        broadcastChannel = nil
        if let pChannel = presenceChannel {
            Task {
                await pChannel.untrack()
                await supabase.client.realtimeV2.removeChannel(pChannel)
            }
        }
        presenceChannel = nil
        onlineUserIds = []
        buffer.tearDown()
    }

    func refreshEvents() async {
        do {
            events = try await supabase.fetchEvents(sessionId: sessionId)
        } catch {
            print("[GameBoardVM] refreshEvents error: \(error)")
        }
    }

    // MARK: - Life Tracking

    func adjustLife(playerId: String, delta: Int) {
        guard let player = players.first(where: { $0.id == playerId }) else { return }
        let key = "\(playerId):life"
        optimisticDeltas[key, default: 0] += delta
        print("[GameBoardVM] adjustLife: player=\(playerId.prefix(8)) delta=\(delta) dbLife=\(player.lifeTotal) optimistic=\(optimisticDeltas[key] ?? 0)")
        pulseTriggers[key] = PulseInfo(
            direction: delta > 0 ? .positive : .negative,
            intensity: abs(delta) >= 5 ? .heavy : .light,
            timestamp: Date()
        )
        buffer.addDelta(playerId: playerId, type: .life, delta: delta, currentValue: player.lifeTotal)
        HapticService.shared.lifeDelta(delta)
        broadcastDelta(playerId: playerId, type: "life", delta: delta)
    }

    func adjustPoison(playerId: String, delta: Int) {
        guard let player = players.first(where: { $0.id == playerId }) else { return }
        let key = "\(playerId):poison"
        optimisticDeltas[key, default: 0] += delta
        pulseTriggers[key] = PulseInfo(direction: delta > 0 ? .positive : .negative, intensity: .light, timestamp: Date())
        buffer.addDelta(playerId: playerId, type: .poison, delta: delta, currentValue: player.poisonCounters)
        HapticService.shared.heavyTap()
        broadcastDelta(playerId: playerId, type: "poison", delta: delta)
    }

    func adjustCommanderDamage(receiverId: String, dealerId: String, delta: Int) {
        let cd = commanderDamage.first { $0.receiverId == receiverId && $0.dealerId == dealerId }
        let current = cd?.damage ?? 0
        let key = "\(receiverId):commander:\(dealerId)"
        optimisticDeltas[key, default: 0] += delta
        buffer.addDelta(playerId: receiverId, type: .commander, delta: delta, currentValue: current, dealerId: dealerId)
        HapticService.shared.heavyTap()
        broadcastDelta(playerId: receiverId, type: "commander", delta: delta, dealerId: dealerId)
    }

    func toggleMonarch(playerId: String?) async {
        await buffer.flushAll()
        do {
            try await supabase.setMonarch(sessionId: sessionId, newHolderId: playerId)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func toggleInitiative(playerId: String?) async {
        await buffer.flushAll()
        do {
            try await supabase.setInitiative(sessionId: sessionId, newHolderId: playerId)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func endGame(winnerId: String?, isDraw: Bool) async {
        await buffer.flushAll()
        do {
            var payload: [String: String] = ["is_draw": String(isDraw)]
            if let winnerId { payload["winner_id"] = winnerId }
            try await supabase.insertGameEvent(
                sessionId: sessionId, eventType: "game_end", payload: payload
            )
            try await supabase.updateSession(sessionId: sessionId, updates: [
                "status": .string("ended"),
                "winner_id": winnerId.map { .string($0) } ?? .null,
                "is_draw": .bool(isDraw),
                "ended_at": .string(ISO8601DateFormatter().string(from: Date())),
            ])
        } catch {
            self.error = error.localizedDescription
        }
    }

    func undo(eventSequence: Int) async {
        buffer.clearAll()
        optimisticDeltas.removeAll()
        remoteOptimisticDeltas.removeAll()
        do {
            try await supabase.undoToEvent(sessionId: sessionId, targetSequence: eventSequence)
        } catch {
            self.error = error.localizedDescription
        }
    }

    // MARK: - Computed

    func displayLife(for player: SessionPlayer) -> Int {
        let key = "\(player.id):life"
        return player.lifeTotal + (optimisticDeltas[key] ?? 0) + (remoteOptimisticDeltas[key] ?? 0)
    }

    func displayPoison(for player: SessionPlayer) -> Int {
        let key = "\(player.id):poison"
        return max(0, player.poisonCounters + (optimisticDeltas[key] ?? 0) + (remoteOptimisticDeltas[key] ?? 0))
    }

    func displayCommanderDamage(receiverId: String, dealerId: String) -> Int {
        let cd = commanderDamage.first { $0.receiverId == receiverId && $0.dealerId == dealerId }
        let base = cd?.damage ?? 0
        let key = "\(receiverId):commander:\(dealerId)"
        return max(0, base + (optimisticDeltas[key] ?? 0) + (remoteOptimisticDeltas[key] ?? 0))
    }

    func clearPulse(key: String) {
        pulseTriggers.removeValue(forKey: key)
    }

    // MARK: - Player Display Names

    func playerDisplayName(_ player: SessionPlayer) -> String {
        if player.isPlaceholder {
            return player.placeholderName ?? "?"
        }
        guard let userId = player.userId else { return "Player" }
        if let cached = profileCache[userId] {
            return cached.displayName ?? cached.username ?? "Player"
        }
        Task {
            if let profile = try? await supabase.fetchProfile(userId: userId) {
                profileCache[userId] = profile
            }
        }
        return "Player"
    }

    func playerDisplayNameById(_ playerId: String) -> String {
        guard let player = players.first(where: { $0.id == playerId }) else { return "Player" }
        return playerDisplayName(player)
    }

    // MARK: - Broadcast

    private func broadcastDelta(playerId: String, type: String, delta: Int, dealerId: String? = nil) {
        guard let bc = broadcastChannel else { return }
        let msg = BroadcastDelta(playerId: playerId, type: type, delta: delta, dealerId: dealerId, senderId: senderId)
        Task {
            try? await bc.broadcast(event: "delta", message: msg)
        }
    }

    // MARK: - Flush Handler

    private func handleFlush(_ payload: FlushPayload) async {
        print("[GameBoardVM] flush: \(payload.type.rawValue) player=\(payload.playerId.prefix(8)) delta=\(payload.totalDelta) (before=\(payload.snapshotBefore))")
        do {
            switch payload.type {
            case .life:
                let newLife = try await supabase.applyLifeDelta(
                    sessionId: sessionId, playerId: payload.playerId, delta: payload.totalDelta
                )
                print("[GameBoardVM] flush: life RPC success → newLife=\(newLife)")
                // Update local player BEFORE clearing optimistic delta to prevent snap-back
                if let idx = players.firstIndex(where: { $0.id == payload.playerId }) {
                    players[idx].lifeTotal = newLife
                }
                optimisticDeltas.removeValue(forKey: "\(payload.playerId):life")
            case .poison:
                let newPoison = try await supabase.applyPoisonDelta(
                    sessionId: sessionId, playerId: payload.playerId, delta: payload.totalDelta
                )
                print("[GameBoardVM] flush: poison RPC success → newPoison=\(newPoison)")
                if let idx = players.firstIndex(where: { $0.id == payload.playerId }) {
                    players[idx].poisonCounters = newPoison
                }
                optimisticDeltas.removeValue(forKey: "\(payload.playerId):poison")
            case .commander:
                guard let dealerId = payload.dealerId else { return }
                let newDmg = try await supabase.applyCommanderDelta(
                    sessionId: sessionId, receiverId: payload.playerId, dealerId: dealerId, delta: payload.totalDelta
                )
                print("[GameBoardVM] flush: commander RPC success → newDmg=\(newDmg)")
                if let idx = commanderDamage.firstIndex(where: { $0.receiverId == payload.playerId && $0.dealerId == dealerId }) {
                    commanderDamage[idx].damage = newDmg
                }
                optimisticDeltas.removeValue(forKey: "\(payload.playerId):commander:\(dealerId)")
            }
        } catch {
            print("[GameBoardVM] flush FAILED: \(error)")
            self.error = error.localizedDescription
        }
    }
}
