import SwiftUI

struct CommanderDamageSheet: View {
    let player: SessionPlayer
    let vm: GameBoardVM
    @Environment(\.dismiss) private var dismiss

    private var receiverId: String { player.id }

    private var opponents: [SessionPlayer] {
        vm.seatedPlayers.filter { $0.id != player.id }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: DS.spacingL) {
                        ForEach(opponents) { opponent in
                            let dealerId = opponent.id
                            let damage = vm.displayCommanderDamage(receiverId: receiverId, dealerId: dealerId)
                            let isLethal = damage >= AppConstants.commanderDamageLethalThreshold

                            HStack {
                                VStack(alignment: .leading) {
                                    Text(opponent.placeholderName ?? "Opponent")
                                        .font(.system(size: DS.fontBody, weight: .medium))
                                        .foregroundStyle(Color.textPrimary)
                                    Text("commander damage")
                                        .font(.system(size: DS.fontCaption))
                                        .foregroundStyle(Color.textMuted)
                                }

                                Spacer()

                                HStack(spacing: DS.spacingM) {
                                    Button {
                                        vm.adjustCommanderDamage(receiverId: receiverId, dealerId: dealerId, delta: -1)
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .font(.system(size: 28))
                                            .foregroundStyle(Color.textMuted)
                                    }

                                    Text("\(damage)")
                                        .font(.system(size: DS.fontTitle2, weight: .bold, design: .monospaced))
                                        .foregroundStyle(isLethal ? Color.commanderLethal : Color.commanderDamage)
                                        .frame(minWidth: 40)
                                        .contentTransition(.numericText())

                                    Button {
                                        vm.adjustCommanderDamage(receiverId: receiverId, dealerId: dealerId, delta: 1)
                                    } label: {
                                        Image(systemName: "plus.circle.fill")
                                            .font(.system(size: 28))
                                            .foregroundStyle(Color.commanderDamage)
                                    }
                                }
                            }
                            .padding(DS.spacingL)
                            .background(isLethal ? Color.commanderLethal.opacity(0.1) : Color.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.radiusMedium)
                                    .strokeBorder(isLethal ? Color.commanderLethal.opacity(0.3) : Color.borderDefault, lineWidth: 1)
                            )
                        }
                    }
                    .padding(DS.spacingL)
                }
            }
            .navigationTitle("Commander Damage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Color.monarchColor)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
