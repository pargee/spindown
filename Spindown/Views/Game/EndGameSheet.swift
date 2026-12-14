import SwiftUI

struct EndGameSheet: View {
    let vm: GameBoardVM
    @Environment(\.dismiss) private var dismiss
    @State private var selectedWinner: String?
    @State private var isDraw = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: DS.spacingXXL) {
                            Text("Who won?")
                                .font(.system(size: DS.fontTitle2, weight: .bold))
                                .foregroundStyle(Color.textPrimary)

                            ForEach(vm.seatedPlayers) { player in
                                Button {
                                    selectedWinner = player.id
                                    isDraw = false
                                } label: {
                                    HStack {
                                        Text(vm.playerDisplayName(player))
                                            .font(.system(size: DS.fontBody, weight: .medium))
                                            .foregroundStyle(Color.textPrimary)
                                        Spacer()
                                        if selectedWinner == player.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(Color.monarchColor)
                                        }
                                    }
                                    .padding(DS.spacingL)
                                    .background(
                                        selectedWinner == player.id
                                            ? Color.monarchColor.opacity(0.15)
                                            : Color.cardBackground
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DS.radiusMedium)
                                            .strokeBorder(
                                                selectedWinner == player.id
                                                    ? Color.monarchColor
                                                    : Color.borderDefault,
                                                lineWidth: 1
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }

                            // Draw option
                            Button {
                                isDraw = true
                                selectedWinner = nil
                            } label: {
                                HStack {
                                    Text("Draw")
                                        .font(.system(size: DS.fontBody, weight: .medium))
                                        .foregroundStyle(Color.textPrimary)
                                    Spacer()
                                    if isDraw {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(Color.monarchColor)
                                    }
                                }
                                .padding(DS.spacingL)
                                .background(isDraw ? Color.monarchColor.opacity(0.15) : Color.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                                .overlay(
                                    RoundedRectangle(cornerRadius: DS.radiusMedium)
                                        .strokeBorder(isDraw ? Color.monarchColor : Color.borderDefault, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, DS.spacingXXL)
                        .padding(.top, DS.spacingXXL)
                        .padding(.bottom, DS.spacingL)
                    }

                    // Confirm (fixed at bottom)
                    Button {
                        Task {
                            await vm.endGame(winnerId: selectedWinner, isDraw: isDraw)
                            dismiss()
                        }
                    } label: {
                        Text("End Game")
                            .font(.system(size: DS.fontBody, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(
                                (selectedWinner != nil || isDraw)
                                    ? Color.lifeNegative
                                    : Color.zinc700
                            )
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                    }
                    .disabled(selectedWinner == nil && !isDraw)
                    .padding(.horizontal, DS.spacingXXL)
                    .padding(.bottom, DS.spacingXXL)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
