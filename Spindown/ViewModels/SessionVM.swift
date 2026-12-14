import SwiftUI

@Observable
@MainActor
final class SessionVM {
    // Create session state
    var selectedFormat: FormatId = .commander
    var playerCount: Int = 4
    var customStartingLife: Int?
    var customCommanderDamage: Bool?
    var customPoison: Bool?
    var customTeamBased: Bool?

    // Join session state
    var joinCode: String = ""

    // Operation state
    private(set) var isCreating = false
    private(set) var isJoining = false
    private(set) var error: String?

    private let supabase = SupabaseService.shared

    var selectedFormatInfo: GameFormat? {
        FORMATS[selectedFormat]
    }

    func updateFormat(_ formatId: FormatId) {
        selectedFormat = formatId
        if let format = FORMATS[formatId] {
            playerCount = format.defaultPlayerCount
            customStartingLife = nil
            customCommanderDamage = nil
            customPoison = nil
            customTeamBased = nil
        }
    }

    // MARK: - Create Session

    func createSession() async -> String? {
        guard let userId = supabase.currentUserId else {
            error = "Not authenticated"
            return nil
        }

        guard let format = FORMATS[selectedFormat] else {
            error = "Invalid format"
            return nil
        }

        isCreating = true
        error = nil

        do {
            let code = AppConstants.generateSessionCode()
            let startingLife = customStartingLife ?? format.defaultLife
            let sessionId = UUID().uuidString.lowercased()

            let session = GameSession(
                id: sessionId,
                hostId: userId,
                code: code,
                formatId: selectedFormat.rawValue,
                playerCount: playerCount,
                status: .waiting,
                winnerId: nil,
                isDraw: false,
                customStartingLife: customStartingLife,
                customCommanderDamage: customCommanderDamage,
                customPoison: customPoison,
                customTeamBased: customTeamBased,
                participantIds: [userId],
                createdAt: Date(),
                startedAt: nil,
                endedAt: nil
            )

            try await supabase.insertSession(session)

            let hostPlayer = SessionPlayer(
                id: UUID().uuidString.lowercased(),
                sessionId: sessionId,
                userId: userId,
                placeholderName: nil,
                seatPosition: format.maxPlayers == 2 ? 0 : nil,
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

            try await supabase.insertSessionPlayer(hostPlayer)

            isCreating = false
            return sessionId

        } catch {
            self.error = error.localizedDescription
            isCreating = false
            return nil
        }
    }

    // MARK: - Join Session

    func joinSessionByCode() async -> String? {
        let code = joinCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard code.count == AppConstants.sessionCodeLength else {
            error = "Code must be \(AppConstants.sessionCodeLength) characters"
            return nil
        }

        isJoining = true
        error = nil

        do {
            let result = try await supabase.joinSessionByCode(code)
            isJoining = false
            return result.sessionId
        } catch {
            self.error = error.localizedDescription
            isJoining = false
            return nil
        }
    }
}
