import SwiftUI
@preconcurrency import Supabase

@Observable
@MainActor
final class DashboardVM {
    private(set) var mySessions: [GameSession] = []
    private(set) var friendSessions: [GameSession] = []
    private(set) var isLoading = true
    private(set) var error: String?

    private let supabase = SupabaseService.shared
    private var realtimeChannel: RealtimeChannelV2?
    private var observeTask: Task<Void, Never>?

    func startObserving() {
        guard let userId = supabase.currentUserId else {
            isLoading = false
            return
        }

        // Initial fetch
        Task {
            do {
                mySessions = try await supabase.fetchMySessions(userId: userId)
                await fetchFriendSessions(userId: userId)
                isLoading = false
            } catch {
                self.error = error.localizedDescription
                isLoading = false
            }
        }

        // Realtime subscription for game_sessions changes
        let channel = supabase.client.realtimeV2.channel("dashboard-sessions")
        realtimeChannel = channel

        let supa = supabase
        observeTask = Task {
            let changes = await channel.postgresChange(
                AnyAction.self,
                schema: "public",
                table: "game_sessions"
            )
            await channel.subscribe()

            for await _ in changes {
                guard let userId = await supa.currentUserId else { continue }
                do {
                    let sessions = try await supa.fetchMySessions(userId: userId)
                    await MainActor.run { self.mySessions = sessions }
                    await self.fetchFriendSessions(userId: userId)
                } catch {
                    // Silently handle refresh errors
                }
            }
        }
    }

    private func fetchFriendSessions(userId: String) async {
        do {
            let friendships = try await supabase.fetchFriendships(userId: userId)
            let friendIds = friendships
                .filter { $0.status == .accepted }
                .map { $0.userId == userId ? $0.friendId : $0.userId }
            guard !friendIds.isEmpty else {
                friendSessions = []
                return
            }
            let sessions = try await supabase.fetchSessionsForUsers(userIds: friendIds)
            friendSessions = sessions.filter { !$0.participantIds.contains(userId) }
        } catch {
            // Silently handle friend session errors
        }
    }

    func stopObserving() {
        observeTask?.cancel()
        observeTask = nil
        if let channel = realtimeChannel {
            Task { await supabase.client.realtimeV2.removeChannel(channel) }
        }
        realtimeChannel = nil
    }

    // MARK: - Session Helpers

    func players(for session: GameSession) async -> [SessionPlayer] {
        do {
            return try await supabase.fetchSessionPlayers(sessionId: session.id)
                .filter { $0.leftAt == nil }
                .sorted { ($0.joinedAt ?? .distantPast) < ($1.joinedAt ?? .distantPast) }
        } catch {
            return []
        }
    }

    func format(for session: GameSession) -> GameFormat? {
        guard let formatId = FormatId(rawValue: session.formatId) else { return nil }
        return FORMATS[formatId]
    }

    func hostProfile(for session: GameSession) async -> Profile? {
        try? await supabase.fetchProfile(userId: session.hostId)
    }
}
