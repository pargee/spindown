import SwiftUI

struct PlayerCardView: View {
    let player: SessionPlayer
    let seatIndex: Int
    let vm: GameBoardVM

    private var playerId: String { player.id }
    private var isCurrentUser: Bool { player.userId == SupabaseService.shared.currentUserId }

    private var poisonCount: Int {
        vm.displayPoison(for: player)
    }

    private var commanderDamageEntries: [(dealerSeatIndex: Int, damage: Int)] {
        vm.seatedPlayers
            .filter { $0.id != player.id }
            .compactMap { opponent in
                let damage = vm.displayCommanderDamage(receiverId: playerId, dealerId: opponent.id)
                guard damage > 0 else { return nil }
                return (dealerSeatIndex: opponent.seatPosition ?? 0, damage: damage)
            }
    }

    var body: some View {
        LifeTouchZone(
            life: vm.displayLife(for: player),
            pendingDelta: vm.optimisticDeltas["\(playerId):life"] ?? 0,
            playerName: vm.playerDisplayName(player),
            isCurrentUser: isCurrentUser,
            isPlaceholder: player.isPlaceholder,
            isOnline: !player.isPlaceholder && player.userId.map { vm.onlineUserIds.contains($0) } ?? false,
            seatIndex: seatIndex,
            hasMonarch: player.hasMonarch,
            pulseKey: "\(playerId):life",
            pulseTrigger: vm.pulseTriggers["\(playerId):life"],
            poisonCount: poisonCount,
            commanderDamageEntries: commanderDamageEntries,
            onIncrement: { vm.adjustLife(playerId: playerId, delta: 1) },
            onDecrement: { vm.adjustLife(playerId: playerId, delta: -1) },
            onIncrementFive: { vm.adjustLife(playerId: playerId, delta: 5) },
            onDecrementFive: { vm.adjustLife(playerId: playerId, delta: -5) },
            onClearPulse: { vm.clearPulse(key: "\(playerId):life") }
        )
    }
}
