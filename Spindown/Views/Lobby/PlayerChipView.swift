import SwiftUI

struct PlayerChipView: View {
    let name: String
    let isCurrentUser: Bool
    let isPlaceholder: Bool
    let isOnline: Bool
    let teamId: Int?

    var body: some View {
        HStack(spacing: DS.spacingXS) {
            if isPlaceholder {
                Text("PROXY")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Color.textMuted)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Color.zinc700)
                    .clipShape(Capsule())
            }

            if isOnline {
                Circle()
                    .fill(Color.statusActive)
                    .frame(width: 6, height: 6)
            }

            Text(name)
                .font(.system(size: DS.fontSmall, weight: isCurrentUser ? .bold : .medium))
                .foregroundStyle(isCurrentUser ? Color.monarchColor : Color.textPrimary)

            if let teamId {
                Text(teamId == 0 ? "A" : "B")
                    .font(.system(size: DS.fontCaption, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(teamId == 0 ? Color.teamA : Color.teamB)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
        }
        .padding(.horizontal, DS.spacingM)
        .padding(.vertical, DS.spacingS)
        .background(isCurrentUser ? Color.monarchColor.opacity(0.15) : Color.cardBackground)
        .clipShape(Capsule())
        .overlay(
            Capsule().strokeBorder(
                isCurrentUser ? Color.monarchColor.opacity(0.4) : Color.borderDefault,
                lineWidth: 1
            )
        )
    }
}
