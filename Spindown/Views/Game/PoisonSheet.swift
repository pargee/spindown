import SwiftUI

struct PoisonSheet: View {
    let vm: GameBoardVM
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: DS.spacingL) {
                        ForEach(vm.seatedPlayers) { player in
                            let poison = vm.displayPoison(for: player)
                            let isLethal = poison >= AppConstants.poisonLethalThreshold

                            HStack {
                                VStack(alignment: .leading) {
                                    Text(vm.playerDisplayName(player))
                                        .font(.system(size: DS.fontBody, weight: .medium))
                                        .foregroundStyle(Color.textPrimary)
                                    Text("poison counters")
                                        .font(.system(size: DS.fontCaption))
                                        .foregroundStyle(Color.textMuted)
                                }

                                Spacer()

                                HStack(spacing: DS.spacingM) {
                                    Button {
                                        vm.adjustPoison(playerId: player.id, delta: -1)
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .font(.system(size: 28))
                                            .foregroundStyle(Color.textMuted)
                                    }

                                    Text("\(poison)")
                                        .font(.system(size: DS.fontTitle2, weight: .bold, design: .monospaced))
                                        .foregroundStyle(isLethal ? Color.poisonLethal : Color.poisonColor)
                                        .frame(minWidth: 40)
                                        .contentTransition(.numericText())

                                    Button {
                                        vm.adjustPoison(playerId: player.id, delta: 1)
                                    } label: {
                                        Image(systemName: "plus.circle.fill")
                                            .font(.system(size: 28))
                                            .foregroundStyle(Color.poisonColor)
                                    }
                                }
                            }
                            .padding(DS.spacingL)
                            .background(isLethal ? Color.poisonLethal.opacity(0.1) : Color.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.radiusMedium)
                                    .strokeBorder(isLethal ? Color.poisonLethal.opacity(0.3) : Color.borderDefault, lineWidth: 1)
                            )
                        }
                    }
                    .padding(DS.spacingL)
                }
            }
            .navigationTitle("Poison Counters")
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
