import SwiftUI

struct HistoryDetailView: View {
    let session: GameSession
    let format: GameFormat?
    let winnerName: String?

    @State private var players: [SessionPlayer] = []
    @State private var events: [GameEvent] = []
    @State private var isLoading = true
    @State private var profileCache: [String: Profile] = [:]

    private let supabase = SupabaseService.shared

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            if isLoading {
                ProgressView()
                    .tint(Color.textPrimary)
            } else {
                List {
                    // Game Info
                    Section("Game Info") {
                        row("Format", value: format?.name ?? session.formatId)
                        row("Code", value: session.code)
                        row("Players", value: "\(session.playerCount)")
                        if let endedAt = session.endedAt {
                            row("Ended", value: relativeTimeString(endedAt))
                        }
                        if session.isDraw {
                            row("Result", value: "Draw")
                        } else if let winnerName {
                            HStack {
                                Text("Winner")
                                    .foregroundStyle(Color.textSecondary)
                                Spacer()
                                Label(winnerName, systemImage: "trophy.fill")
                                    .foregroundStyle(Color.monarchColor)
                            }
                        }
                    }

                    // Players
                    Section("Players") {
                        ForEach(allPlayers) { player in
                            HStack {
                                Text(playerDisplayName(player))
                                    .foregroundStyle(Color.textPrimary)
                                if player.isPlaceholder {
                                    Text("PROXY")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(Color.textMuted)
                                        .padding(.horizontal, 3)
                                        .padding(.vertical, 1)
                                        .background(Color.zinc700)
                                        .clipShape(Capsule())
                                }
                                Spacer()
                                if session.winnerId != nil,
                                   let userId = player.userId,
                                   userId == session.winnerId {
                                    Image(systemName: "trophy.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color.monarchColor)
                                }
                                Text("Life: \(player.lifeTotal)")
                                    .font(.system(size: DS.fontSmall))
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                    }

                    // Combat Log
                    if !events.isEmpty {
                        Section("Combat Log") {
                            ForEach(events, id: \.id) { event in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(eventDescription(event))
                                        .font(.system(size: DS.fontBody))
                                        .foregroundStyle(Color.textPrimary)
                                    Text("#\(event.sequence)")
                                        .font(.system(size: DS.fontCaption))
                                        .foregroundStyle(Color.textMuted)
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Game Details")
        .toolbarColorScheme(.dark, for: .navigationBar)
        .task { await loadData() }
    }

    private var allPlayers: [SessionPlayer] {
        players.sorted { ($0.seatPosition ?? 999) < ($1.seatPosition ?? 999) }
    }

    private func row(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(Color.textSecondary)
            Spacer()
            Text(value)
                .foregroundStyle(Color.textPrimary)
        }
    }

    private func loadData() async {
        do {
            players = try await supabase.fetchSessionPlayers(sessionId: session.id)
            events = try await supabase.fetchEvents(sessionId: session.id)
            // Pre-fetch profiles for display names
            let userIds = Set(players.compactMap { $0.userId })
            for uid in userIds {
                if let profile = try? await supabase.fetchProfile(userId: uid) {
                    profileCache[uid] = profile
                }
            }
        } catch {
            print("[HistoryDetailView] loadData error: \(error)")
        }
        isLoading = false
    }

    private func playerDisplayName(_ player: SessionPlayer) -> String {
        if player.isPlaceholder {
            return player.placeholderName ?? "?"
        }
        guard let userId = player.userId else { return "Player" }
        if let cached = profileCache[userId] {
            return cached.displayName ?? cached.username ?? "Player"
        }
        return "Player"
    }

    private func playerName(_ id: String?) -> String {
        guard let id else { return "Player" }
        if let player = players.first(where: { $0.id == id }) {
            return playerDisplayName(player)
        }
        if let player = players.first(where: { $0.userId == id }) {
            return playerDisplayName(player)
        }
        return "Player"
    }

    private func relativeTimeString(_ date: Date) -> String {
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "Just now" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes) min\(minutes == 1 ? "" : "s") ago" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours) hr\(hours == 1 ? "" : "s") ago" }
        let days = hours / 24
        if days < 7 { return "\(days) day\(days == 1 ? "" : "s") ago" }
        let weeks = days / 7
        if days < 30 { return "\(weeks) week\(weeks == 1 ? "" : "s") ago" }
        let months = days / 30
        return "\(months) month\(months == 1 ? "" : "s") ago"
    }

    private func eventDescription(_ event: GameEvent) -> String {
        let name = playerName(event.targetPlayerId)
        let p = event.payload

        switch event.eventType {
        case .lifeChange:
            if let delta = p?["delta"], let before = p?["before"], let after = p?["after"] {
                let sign = (Int(delta) ?? 0) >= 0 ? "+" : ""
                return "\(name): \(sign)\(delta) life (\(before)\u{2192}\(after))"
            }
            return "\(name): life change"

        case .poisonChange:
            if let delta = p?["delta"], let before = p?["before"], let after = p?["after"] {
                let sign = (Int(delta) ?? 0) >= 0 ? "+" : ""
                return "\(name): \(sign)\(delta) poison (\(before)\u{2192}\(after))"
            }
            return "\(name): poison change"

        case .commanderDamage:
            let dealerName = playerName(p?["dealer_id"])
            if let delta = p?["delta"] {
                let sign = (Int(delta) ?? 0) >= 0 ? "+" : ""
                return "\(name): \(sign)\(delta) commander damage from \(dealerName)"
            }
            return "\(name): commander damage from \(dealerName)"

        case .monarchChange:
            return "\(name) became the Monarch"

        case .initiativeChange:
            return "\(name) took the Initiative"

        case .turnChange:
            return "Turn changed"

        case .playerJoin:
            return "\(name) joined"

        case .playerLeave:
            return "\(name) left"

        case .gameStart:
            return "Game started"

        case .gameEnd:
            if p?["is_draw"] == "true" {
                return "Game ended \u{2014} Draw"
            }
            return "Game ended"
        }
    }
}
