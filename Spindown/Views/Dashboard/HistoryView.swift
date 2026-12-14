import SwiftUI

struct HistoryView: View {
    @State private var vm = HistoryVM()

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            if vm.isLoading {
                ProgressView()
                    .tint(Color.textPrimary)
            } else if vm.endedSessions.isEmpty {
                VStack(spacing: DS.spacingL) {
                    Image(systemName: "clock")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.textMuted)
                    Text("No game history")
                        .font(.system(size: DS.fontTitle3, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                }
            } else {
                List(vm.endedSessions) { session in
                    NavigationLink {
                        HistoryDetailView(session: session, format: vm.format(for: session), winnerName: vm.winnerName(for: session))
                    } label: {
                        HistoryRowView(session: session, format: vm.format(for: session), winnerName: vm.winnerName(for: session))
                    }
                    .listRowBackground(Color.cardBackground)
                    .listRowSeparatorTint(Color.borderSubtle)
                }
                .scrollContentBackground(.hidden)
                .listStyle(.plain)
            }
        }
        .navigationTitle("Game History")
        .toolbarColorScheme(.dark, for: .navigationBar)
        .task { await vm.fetchHistory() }
    }
}

private struct HistoryRowView: View {
    let session: GameSession
    let format: GameFormat?
    let winnerName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spacingS) {
            HStack {
                Text(format?.shortName ?? session.formatId.uppercased())
                    .font(.system(size: DS.fontSmall, weight: .bold))
                    .foregroundStyle(Color.textPrimary)
                    .padding(.horizontal, DS.spacingS)
                    .padding(.vertical, DS.spacingXS)
                    .background(Color.zinc700)
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusSmall))

                Spacer()

                Text(session.code)
                    .font(.system(size: DS.fontSmall, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.textMuted)
            }

            HStack {
                Text(format?.name ?? session.formatId)
                    .font(.system(size: DS.fontBody))
                    .foregroundStyle(Color.textPrimary)

                Spacer()

                HStack(spacing: DS.spacingXS) {
                    Image(systemName: "person.2")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.textMuted)
                    Text("\(session.playerCount)")
                        .font(.system(size: DS.fontSmall))
                        .foregroundStyle(Color.textSecondary)
                }
            }

            HStack {
                resultLabel
                Spacer()
                if let endedAt = session.endedAt {
                    Text(relativeTimeString(endedAt))
                        .font(.system(size: DS.fontCaption))
                        .foregroundStyle(Color.textMuted)
                }
            }
        }
        .padding(.vertical, DS.spacingXS)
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

    @ViewBuilder
    private var resultLabel: some View {
        if session.isDraw {
            Text("Draw")
                .font(.system(size: DS.fontSmall, weight: .medium))
                .foregroundStyle(Color.statusWaiting)
        } else if session.winnerId != nil {
            Label(winnerName.map { "Winner: \($0)" } ?? "Winner decided", systemImage: "trophy.fill")
                .font(.system(size: DS.fontSmall, weight: .medium))
                .foregroundStyle(Color.monarchColor)
        } else {
            Text("Ended")
                .font(.system(size: DS.fontSmall, weight: .medium))
                .foregroundStyle(Color.textMuted)
        }
    }
}
