import SwiftUI

struct SeatGridView: View {
    let maxSeats: Int
    let seatedPlayers: [SessionPlayer]
    let isHost: Bool
    let currentUserId: String?
    let format: GameFormat?
    let onlineUserIds: Set<String>
    let hostId: String?

    let onClaimSeat: (Int) -> Void
    let onCycleTeam: (Int) -> Void
    let onRemovePlaceholder: (String) -> Void
    let playerDisplayName: (SessionPlayer) -> String

    private let columns = [
        GridItem(.flexible(), spacing: DS.spacingM),
        GridItem(.flexible(), spacing: DS.spacingM),
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: DS.spacingM) {
            ForEach(0..<maxSeats, id: \.self) { seat in
                let player = seatedPlayers.first { $0.seatPosition == seat }
                seatCell(seat: seat, player: player)
            }
        }
    }

    @ViewBuilder
    private func seatCell(seat: Int, player: SessionPlayer?) -> some View {
        if let player {
            VStack(spacing: DS.spacingXS) {
                // Avatar circle
                avatarCircle(seat: seat, player: player)

                HStack(spacing: 4) {
                    if let uid = player.userId, !player.isPlaceholder, onlineUserIds.contains(uid) {
                        Circle()
                            .fill(Color.statusActive)
                            .frame(width: 6, height: 6)
                    }
                    Text(playerDisplayName(player))
                        .font(.system(size: DS.fontBody, weight: .medium))
                        .foregroundStyle(
                            player.userId == currentUserId
                                ? Color.monarchColor
                                : Color.textPrimary
                        )
                }

                // HOST badge
                if player.userId == hostId {
                    Text("HOST")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color.monarchColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.monarchColor.opacity(0.15))
                        .clipShape(Capsule())
                }

                HStack(spacing: 4) {
                    Text("Seat \(seat + 1)")
                        .font(.system(size: DS.fontCaption))
                        .foregroundStyle(Color.textMuted)
                    if player.isPlaceholder {
                        Text("PROXY")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color.textMuted)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.zinc700)
                            .clipShape(Capsule())
                    }
                }

                if format?.isTeamBased == true {
                    Button {
                        onCycleTeam(seat)
                    } label: {
                        teamBadge(player.teamId)
                    }
                }

                if player.isPlaceholder && isHost {
                    Button {
                        onRemovePlaceholder(player.id)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(Color.textMuted)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 100)
            .padding(DS.spacingL)
            .background(
                LinearGradient(
                    colors: [ManaColor.forSeat(seat).bgColor, Color.cardBackground],
                    startPoint: .topLeading,
                    endPoint: .center
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
            .overlay(alignment: .leading) {
                UnevenRoundedRectangle(
                    topLeadingRadius: DS.radiusMedium,
                    bottomLeadingRadius: DS.radiusMedium,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 0
                )
                .fill(ManaColor.forSeat(seat).color)
                .frame(width: 3)
            }
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusMedium)
                    .strokeBorder(
                        player.userId == currentUserId
                            ? Color.monarchColor.opacity(0.4)
                            : ManaColor.forSeat(seat).borderColor,
                        lineWidth: 1
                    )
            )
        } else {
            Button {
                onClaimSeat(seat)
            } label: {
                VStack(spacing: DS.spacingXS) {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 24))
                        .foregroundStyle(Color.textMuted)
                    Text("Seat \(seat + 1)")
                        .font(.system(size: DS.fontCaption))
                        .foregroundStyle(Color.textMuted)
                }
                .frame(maxWidth: .infinity, minHeight: 100)
                .padding(DS.spacingL)
                .background(Color.cardBackground.opacity(0.5))
                .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.radiusMedium)
                        .strokeBorder(Color.borderDefault, style: StrokeStyle(lineWidth: 1, dash: [6]))
                )
            }
        }
    }

    // MARK: - Avatar Circle

    private func avatarCircle(seat: Int, player: SessionPlayer) -> some View {
        let name = playerDisplayName(player)
        let initial = String(name.prefix(1)).uppercased()
        let mana = ManaColor.forSeat(seat)

        return ZStack {
            Circle()
                .fill(mana.bgColor)
                .overlay(Circle().strokeBorder(mana.color.opacity(0.3), lineWidth: 1))
            Text(initial)
                .font(.system(size: DS.fontBody, weight: .bold))
                .foregroundStyle(mana.color)
        }
        .frame(width: 40, height: 40)
    }

    private func teamBadge(_ teamId: Int?) -> some View {
        Group {
            if let teamId {
                Text("Team \(teamId == 0 ? "A" : "B")")
                    .font(.system(size: DS.fontCaption, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, DS.spacingS)
                    .padding(.vertical, 2)
                    .background(teamId == 0 ? Color.teamA : Color.teamB)
                    .clipShape(Capsule())
            } else {
                Text("No Team")
                    .font(.system(size: DS.fontCaption))
                    .foregroundStyle(Color.textMuted)
                    .padding(.horizontal, DS.spacingS)
                    .padding(.vertical, 2)
                    .background(Color.zinc700)
                    .clipShape(Capsule())
            }
        }
    }
}
