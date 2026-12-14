#if DEBUG
import SwiftUI

/// DEBUG-only launch-argument harness for rendering populated screens in Simulator
/// without requiring live Supabase or OAuth credentials:
///
///     xcrun simctl launch <device> com.spindown.app -screenshot board
///     xcrun simctl launch <device> com.spindown.app -screenshot lobby
///
@MainActor
enum DemoScreenshots {
    enum Mode: String {
        case board
        case lobby
    }

    static var mode: Mode? {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-screenshot"), idx + 1 < args.count else {
            return nil
        }
        return Mode(rawValue: args[idx + 1])
    }

    @ViewBuilder
    static func view(for mode: Mode) -> some View {
        switch mode {
        case .board:
            GameBoardView(vm: makeBoardVM())
        case .lobby:
            NavigationStack {
                LobbyView(vm: makeLobbyVM())
            }
        }
    }

    private static let hostId = "demo-user-1"
    private static let profiles: [String: Profile] = [
        "demo-user-1": Profile(id: "demo-user-1", username: "alex", displayName: "Alex", avatarUrl: nil, createdAt: nil),
        "demo-user-2": Profile(id: "demo-user-2", username: "sam", displayName: "Sam", avatarUrl: nil, createdAt: nil),
        "demo-user-3": Profile(id: "demo-user-3", username: "jordan", displayName: "Jordan", avatarUrl: nil, createdAt: nil),
        "demo-user-4": Profile(id: "demo-user-4", username: "riley", displayName: "Riley", avatarUrl: nil, createdAt: nil),
    ]

    private static func makeBoardVM() -> GameBoardVM {
        SupabaseService.shared.setCurrentUser(hostId)
        let session = GameSession(
            id: "demo-session",
            hostId: hostId,
            code: "K7M4P",
            formatId: FormatId.commander.rawValue,
            playerCount: 4,
            status: .active,
            winnerId: nil,
            isDraw: false,
            customStartingLife: nil,
            customCommanderDamage: nil,
            customPoison: nil,
            customTeamBased: nil,
            participantIds: ["demo-user-1", "demo-user-2", "demo-user-3", "demo-user-4"],
            createdAt: Date(),
            startedAt: Date(),
            endedAt: nil
        )
        let players: [SessionPlayer] = [
            SessionPlayer(
                id: "p1", sessionId: "demo-session", userId: "demo-user-1", placeholderName: nil,
                seatPosition: 0, seatPositionAtLeave: nil, teamId: nil,
                lifeTotal: 34, poisonCounters: 0, hasMonarch: true, hasInitiative: false,
                joinedAt: Date(), leftAt: nil, firstViewedAt: Date()
            ),
            SessionPlayer(
                id: "p2", sessionId: "demo-session", userId: "demo-user-2", placeholderName: nil,
                seatPosition: 1, seatPositionAtLeave: nil, teamId: nil,
                lifeTotal: 28, poisonCounters: 2, hasMonarch: false, hasInitiative: false,
                joinedAt: Date(), leftAt: nil, firstViewedAt: Date()
            ),
            SessionPlayer(
                id: "p3", sessionId: "demo-session", userId: "demo-user-3", placeholderName: nil,
                seatPosition: 2, seatPositionAtLeave: nil, teamId: nil,
                lifeTotal: 41, poisonCounters: 0, hasMonarch: false, hasInitiative: false,
                joinedAt: Date(), leftAt: nil, firstViewedAt: Date()
            ),
            SessionPlayer(
                id: "p4", sessionId: "demo-session", userId: "demo-user-4", placeholderName: nil,
                seatPosition: 3, seatPositionAtLeave: nil, teamId: nil,
                lifeTotal: 19, poisonCounters: 4, hasMonarch: false, hasInitiative: false,
                joinedAt: Date(), leftAt: nil, firstViewedAt: Date()
            ),
        ]
        let commanderDamage: [CommanderDamage] = [
            CommanderDamage(id: "cd1", sessionId: "demo-session", receiverId: "p2", dealerId: "p1", damage: 7),
            CommanderDamage(id: "cd2", sessionId: "demo-session", receiverId: "p4", dealerId: "p1", damage: 12),
            CommanderDamage(id: "cd3", sessionId: "demo-session", receiverId: "p4", dealerId: "p3", damage: 5),
            CommanderDamage(id: "cd4", sessionId: "demo-session", receiverId: "p1", dealerId: "p3", damage: 4),
        ]
        return GameBoardVM(
            demoSession: session,
            players: players,
            commanderDamage: commanderDamage,
            profiles: profiles,
            onlineUserIds: ["demo-user-1", "demo-user-2", "demo-user-3", "demo-user-4"]
        )
    }

    private static func makeLobbyVM() -> LobbyVM {
        SupabaseService.shared.setCurrentUser(hostId)
        let session = GameSession(
            id: "demo-lobby",
            hostId: hostId,
            code: "K7M4P",
            formatId: FormatId.commander.rawValue,
            playerCount: 4,
            status: .waiting,
            winnerId: nil,
            isDraw: false,
            customStartingLife: nil,
            customCommanderDamage: nil,
            customPoison: nil,
            customTeamBased: nil,
            participantIds: ["demo-user-1", "demo-user-2", "demo-user-3", "demo-user-4"],
            createdAt: Date(),
            startedAt: nil,
            endedAt: nil
        )
        let players: [SessionPlayer] = [
            SessionPlayer(
                id: "p1", sessionId: "demo-lobby", userId: "demo-user-1", placeholderName: nil,
                seatPosition: 0, seatPositionAtLeave: nil, teamId: nil,
                lifeTotal: 40, poisonCounters: 0, hasMonarch: false, hasInitiative: false,
                joinedAt: Date(), leftAt: nil, firstViewedAt: Date()
            ),
            SessionPlayer(
                id: "p2", sessionId: "demo-lobby", userId: "demo-user-2", placeholderName: nil,
                seatPosition: 1, seatPositionAtLeave: nil, teamId: nil,
                lifeTotal: 40, poisonCounters: 0, hasMonarch: false, hasInitiative: false,
                joinedAt: Date(), leftAt: nil, firstViewedAt: Date()
            ),
            SessionPlayer(
                id: "p3", sessionId: "demo-lobby", userId: "demo-user-3", placeholderName: nil,
                seatPosition: 2, seatPositionAtLeave: nil, teamId: nil,
                lifeTotal: 40, poisonCounters: 0, hasMonarch: false, hasInitiative: false,
                joinedAt: Date(), leftAt: nil, firstViewedAt: Date()
            ),
            SessionPlayer(
                id: "p4", sessionId: "demo-lobby", userId: "demo-user-4", placeholderName: nil,
                seatPosition: nil, seatPositionAtLeave: nil, teamId: nil,
                lifeTotal: 40, poisonCounters: 0, hasMonarch: false, hasInitiative: false,
                joinedAt: Date(), leftAt: nil, firstViewedAt: Date()
            ),
        ]
        return LobbyVM(
            demoSession: session,
            players: players,
            profiles: profiles,
            onlineUserIds: ["demo-user-1", "demo-user-2", "demo-user-3", "demo-user-4"]
        )
    }
}
#endif
