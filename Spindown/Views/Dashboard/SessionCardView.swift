import SwiftUI

struct SessionCardView: View {
    let session: GameSession
    let format: GameFormat?
    let isCurrentUserHost: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spacingS) {
            // Top row: format + status
            HStack {
                Text(format?.shortName ?? session.formatId.uppercased())
                    .font(.system(size: DS.fontSmall, weight: .bold))
                    .foregroundStyle(Color.textPrimary)
                    .padding(.horizontal, DS.spacingS)
                    .padding(.vertical, DS.spacingXS)
                    .background(Color.zinc700)
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusSmall))

                Spacer()

                StatusBadge(status: session.status)
            }

            // Session code
            HStack(spacing: DS.spacingXS) {
                Text(session.code)
                    .font(.system(size: DS.fontTitle2, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.textPrimary)

                if isCurrentUserHost {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.monarchColor)
                        .symbolRenderingMode(.monochrome)
                }
            }

            // Format name
            Text(format?.name ?? session.formatId)
                .font(.system(size: DS.fontSmall))
                .foregroundStyle(Color.textSecondary)

            // Players row
            HStack(spacing: DS.spacingS) {
                Image(systemName: "person.2")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.textMuted)

                Text("\(session.participantIds.count)/\(session.playerCount)")
                    .font(.system(size: DS.fontSmall))
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .padding(DS.spacingL)
        .cardStyle()
        .overlay(alignment: .top) {
            let p = ThemeManager.shared.palette
            LinearGradient(
                colors: [p.manaWhite, p.manaBlue, p.manaBlack, p.manaRed, p.manaGreen],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 3)
            .opacity(0.6)
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: DS.radiusMedium,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: DS.radiusMedium
            ))
        }
    }
}

// MARK: - Status Badge

struct StatusBadge: View {
    let status: SessionStatus

    var body: some View {
        Text(label)
            .font(.system(size: DS.fontCaption, weight: .medium))
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, DS.spacingS)
            .padding(.vertical, 2)
            .background(backgroundColor)
            .clipShape(Capsule())
    }

    private var label: String {
        switch status {
        case .waiting: return "Waiting"
        case .active: return "Active"
        case .ended: return "Ended"
        }
    }

    private var foregroundColor: Color {
        switch status {
        case .waiting: return .black
        case .active: return .black
        case .ended: return Color.textSecondary
        }
    }

    private var backgroundColor: Color {
        switch status {
        case .waiting: return Color.statusWaiting
        case .active: return Color.statusActive
        case .ended: return Color.statusEnded
        }
    }
}
