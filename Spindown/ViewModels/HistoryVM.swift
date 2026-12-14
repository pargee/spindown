import Foundation

@Observable
@MainActor
final class HistoryVM {
    private(set) var endedSessions: [GameSession] = []
    private(set) var isLoading = true
    private(set) var error: String?
    private var winnerNames: [String: String] = [:]

    private let supabase = SupabaseService.shared

    func fetchHistory() async {
        guard let userId = supabase.currentUserId else {
            isLoading = false
            return
        }
        do {
            endedSessions = try await supabase.fetchEndedSessions(userId: userId)
            await resolveWinnerNames()
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    private func resolveWinnerNames() async {
        for session in endedSessions {
            guard let winnerId = session.winnerId else { continue }
            if winnerNames[winnerId] != nil { continue }
            do {
                let players = try await supabase.fetchSessionPlayers(sessionId: session.id)
                guard let winner = players.first(where: { $0.id == winnerId }) else { continue }
                if winner.isPlaceholder {
                    winnerNames[winnerId] = winner.placeholderName ?? "Player"
                } else if let userId = winner.userId,
                          let profile = try? await supabase.fetchProfile(userId: userId) {
                    winnerNames[winnerId] = profile.displayName ?? profile.username ?? "Player"
                }
            } catch {
                continue
            }
        }
    }

    func winnerName(for session: GameSession) -> String? {
        guard let winnerId = session.winnerId else { return nil }
        return winnerNames[winnerId]
    }

    func format(for session: GameSession) -> GameFormat? {
        guard let formatId = FormatId(rawValue: session.formatId) else { return nil }
        return FORMATS[formatId]
    }
}
