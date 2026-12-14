import SwiftUI

struct GameBoardView: View {
    @State private var vm: GameBoardVM
    @State private var showCommanderDamage: SessionPlayer?
    @State private var showCombatLog = false
    @State private var showEndGame = false
    @State private var showPoison = false
    @Environment(\.dismiss) private var dismiss

    init(sessionId: String) {
        _vm = State(initialValue: GameBoardVM(sessionId: sessionId))
    }

    #if DEBUG
    init(vm: GameBoardVM) {
        _vm = State(initialValue: vm)
    }
    #endif

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            if vm.isLoading {
                ProgressView().tint(Color.textPrimary)
            } else if vm.hasEnded {
                VStack(spacing: DS.spacingL) {
                    Image(systemName: "flag.checkered")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.textMuted)
                    Text("Game Over")
                        .font(.system(size: DS.fontTitle1, weight: .bold))
                        .foregroundStyle(Color.textPrimary)

                    if vm.session?.isDraw == true {
                        Text("Draw!")
                            .foregroundStyle(Color.textSecondary)
                    } else if let winnerId = vm.session?.winnerId {
                        Text("\(vm.playerDisplayNameById(winnerId)) wins!")
                            .font(.system(size: DS.fontTitle3, weight: .semibold))
                            .foregroundStyle(Color.monarchColor)
                    }

                    Button("Back to Dashboard") { dismiss() }
                        .foregroundStyle(Color.monarchColor)
                        .padding(.top, DS.spacingXL)
                }
            } else {
                gameGrid
                    .overlay(alignment: .center) {
                        floatingFAB
                    }
            }
        }
        .grainOverlay()
        .navigationBarHidden(true)
        .statusBarHidden(vm.seatedPlayers.count == 2)
        .sheet(item: $showCommanderDamage) { player in
            CommanderDamageSheet(player: player, vm: vm)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showCombatLog) {
            CombatLogView(vm: vm)
        }
        .sheet(isPresented: $showEndGame) {
            EndGameSheet(vm: vm)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showPoison) {
            PoisonSheet(vm: vm)
                .presentationDetents([.medium])
        }
        .onAppear { vm.startObserving() }
        .onDisappear { vm.stopObserving() }
    }

    // MARK: - Game Grid

    @ViewBuilder
    private var gameGrid: some View {
        let players = vm.seatedPlayers
        let count = players.count

        if count == 2 {
            VStack(spacing: 0) {
                playerCard(players[1], seatIndex: players[1].seatPosition ?? 1)
                    .rotationEffect(.degrees(180))
                Divider().background(Color.borderDefault)
                playerCard(players[0], seatIndex: players[0].seatPosition ?? 0)
            }
            .ignoresSafeArea()
        } else {
            GeometryReader { geo in
                let spacing: CGFloat = 2
                let tileWidth = (geo.size.width - spacing) / 2
                let tileHeight = (geo.size.height - spacing) / 2
                let rows = stride(from: 0, to: players.count, by: 2).map { Array(players[$0..<min($0+2, players.count)]) }

                VStack(spacing: spacing) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: spacing) {
                            ForEach(row) { player in
                                playerCard(player, seatIndex: player.seatPosition ?? 0)
                                    .frame(width: tileWidth, height: tileHeight)
                            }
                        }
                    }
                }
            }
        }
    }

    private func playerCard(_ player: SessionPlayer, seatIndex: Int) -> some View {
        PlayerCardView(
            player: player,
            seatIndex: seatIndex,
            vm: vm
        )
    }

    // MARK: - Floating FAB

    private var currentUserPlayer: SessionPlayer? {
        let uid = SupabaseService.shared.currentUserId
        return vm.seatedPlayers.first { $0.userId == uid }
    }

    private var floatingFAB: some View {
        Menu {
            // Top-level quick actions
            if vm.format?.hasPoison ?? true {
                Button {
                    showPoison = true
                } label: {
                    Label("Poison Counters", systemImage: "drop.fill")
                }
            }

            if hasCommanderDamage(format: vm.format, customCommanderDamage: vm.session?.customCommanderDamage) {
                Button {
                    if let player = currentUserPlayer {
                        showCommanderDamage = player
                    }
                } label: {
                    Label("Commander Damage", systemImage: "shield.fill")
                }
            }

            Divider()

            Button {
                showCombatLog = true
            } label: {
                Label("Combat Log", systemImage: "scroll")
            }

            Button {
                showEndGame = true
            } label: {
                Label("End Game", systemImage: "flag.checkered")
            }

            if vm.format?.hasCommanderDamage ?? false {
                Divider()

                Menu("Monarch") {
                    ForEach(vm.seatedPlayers) { player in
                        Button(vm.playerDisplayName(player)) {
                            Task { await vm.toggleMonarch(playerId: player.id) }
                        }
                    }
                    Button("Clear Monarch") {
                        Task { await vm.toggleMonarch(playerId: nil) }
                    }
                }

                Menu("Initiative") {
                    ForEach(vm.seatedPlayers) { player in
                        Button(vm.playerDisplayName(player)) {
                            Task { await vm.toggleInitiative(playerId: player.id) }
                        }
                    }
                    Button("Clear Initiative") {
                        Task { await vm.toggleInitiative(playerId: nil) }
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.black)
                .frame(width: 56, height: 56)
                .background(Color.white)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(Color.borderDefault, lineWidth: 1))
                .shadow(color: ThemeManager.shared.palette.manaWhite.opacity(0.15), radius: 8, x: -2, y: -2)
                .shadow(color: ThemeManager.shared.palette.manaBlue.opacity(0.15), radius: 8, x: 2, y: -2)
                .shadow(color: ThemeManager.shared.palette.manaBlack.opacity(0.15), radius: 8, x: 0, y: 0)
                .shadow(color: ThemeManager.shared.palette.manaRed.opacity(0.15), radius: 8, x: -2, y: 2)
                .shadow(color: ThemeManager.shared.palette.manaGreen.opacity(0.15), radius: 8, x: 2, y: 2)
        }
    }
}
