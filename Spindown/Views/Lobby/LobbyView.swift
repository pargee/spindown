import SwiftUI

struct LobbyView: View {
    @State private var vm: LobbyVM
    @State private var showLeaveConfirm = false
    @Environment(\.dismiss) private var dismiss
    var onStatusChange: (SessionStatus) -> Void = { _ in }

    init(sessionId: String, onStatusChange: @escaping (SessionStatus) -> Void = { _ in }) {
        _vm = State(initialValue: LobbyVM(sessionId: sessionId))
        self.onStatusChange = onStatusChange
    }

    #if DEBUG
    init(vm: LobbyVM) {
        _vm = State(initialValue: vm)
        self.onStatusChange = { _ in }
    }
    #endif

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            if vm.isLoading {
                ProgressView().tint(Color.textPrimary)
            } else if let session = vm.session {
                ScrollView {
                    VStack(spacing: DS.spacingXXL) {
                        // Session Header
                        sessionHeader(session)

                        // Seat Grid
                        VStack(alignment: .leading, spacing: DS.spacingM) {
                            VStack(alignment: .leading, spacing: DS.spacingXS) {
                                Text("SEATS")
                                    .font(.system(size: DS.fontCaption, weight: .semibold))
                                    .foregroundStyle(Color.textMuted)
                                Rectangle()
                                    .fill(Color.monarchColor.opacity(0.3))
                                    .frame(height: 1)
                            }

                            SeatGridView(
                                maxSeats: vm.maxSeats,
                                seatedPlayers: vm.seatedPlayers,
                                isHost: vm.isHost,
                                currentUserId: SupabaseService.shared.currentUserId,
                                format: vm.format,
                                onlineUserIds: vm.onlineUserIds,
                                hostId: vm.session?.hostId,
                                onClaimSeat: { seat in
                                    Task { await vm.claimSeat(seat) }
                                    HapticService.shared.success()
                                },
                                onCycleTeam: { seat in
                                    Task { await vm.cycleTeam(seat: seat) }
                                    HapticService.shared.selectionChanged()
                                },
                                onRemovePlaceholder: { id in
                                    Task { await vm.removePlaceholder(id) }
                                },
                                playerDisplayName: { vm.playerDisplayName($0) }
                            )
                        }

                        // Lobby Players (unseated)
                        if !vm.lobbyPlayers.isEmpty {
                            VStack(alignment: .leading, spacing: DS.spacingM) {
                                VStack(alignment: .leading, spacing: DS.spacingXS) {
                                    Text("LOBBY")
                                        .font(.system(size: DS.fontCaption, weight: .semibold))
                                        .foregroundStyle(Color.textMuted)
                                    Rectangle()
                                        .fill(Color.monarchColor.opacity(0.3))
                                        .frame(height: 1)
                                }

                                FlowLayout(spacing: DS.spacingS) {
                                    ForEach(vm.lobbyPlayers) { player in
                                        PlayerChipView(
                                            name: vm.playerDisplayName(player),
                                            isCurrentUser: player.userId == SupabaseService.shared.currentUserId,
                                            isPlaceholder: player.isPlaceholder,
                                            isOnline: vm.isOnline(player),
                                            teamId: player.teamId
                                        )
                                    }
                                }
                            }
                        }

                        // Host Controls
                        if vm.isHost {
                            hostControls
                        }

                        // Error
                        if let error = vm.error {
                            Text(error)
                                .font(.system(size: DS.fontSmall))
                                .foregroundStyle(.red)
                        }
                    }
                    .padding(DS.spacingL)
                    .padding(.bottom, vm.isHost ? 70 : 0)
                }

                // Start Game Button (fixed at bottom for host)
                if vm.isHost {
                    VStack {
                        Spacer()
                        Button {
                            Task {
                                if await vm.startGame() {
                                    // Session status changes to active,
                                    // SessionRouterView will handle the transition
                                }
                            }
                        } label: {
                            Text("Start Game")
                                .font(.system(size: DS.fontBody, weight: .bold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(vm.canStartGame ? Color.monarchColor : Color.monarchColor.opacity(0.2))
                                .foregroundStyle(vm.canStartGame ? .black : Color.textMuted)
                                .clipShape(RoundedRectangle(cornerRadius: DS.radiusLarge))
                        }
                        .disabled(!vm.canStartGame)
                        .padding(.horizontal, DS.spacingL)
                        .padding(.bottom, DS.spacingL)
                    }
                }
            }
        }
        .grainOverlay()
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showLeaveConfirm = true
                } label: {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .alert("Leave Game", isPresented: $showLeaveConfirm) {
            Button("Leave", role: .destructive) {
                Task {
                    if await vm.leaveSession() {
                        dismiss()
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(vm.isHost
                 ? "You are the host. Leaving will transfer host to another player."
                 : "Are you sure you want to leave this game?")
        }
        .onAppear { vm.startObserving() }
        .onDisappear {
            vm.stopObserving()
            if vm.session?.status == .waiting {
                Task { await vm.leaveSession() }
            }
        }
        .onChange(of: vm.session?.status) { _, newStatus in
            if let newStatus { onStatusChange(newStatus) }
        }
    }

    // MARK: - Session Header

    private func sessionHeader(_ session: GameSession) -> some View {
        VStack(spacing: DS.spacingM) {
            // Code (big, shareable)
            VStack(spacing: DS.spacingXS) {
                Text("SESSION CODE")
                    .font(.system(size: DS.fontCaption, weight: .semibold))
                    .foregroundStyle(Color.textMuted)

                Text(session.code)
                    .font(.system(size: DS.fontLargeTitle, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.monarchColor)
                    .textSelection(.enabled)
            }

            // Format info
            if let format = vm.format {
                HStack(spacing: DS.spacingM) {
                    Label(format.name, systemImage: "gamecontroller")
                    Label("\(format.defaultLife) life", systemImage: "heart")
                }
                .font(.system(size: DS.fontSmall))
                .foregroundStyle(Color.textSecondary)
            }

            // Share button
            if let code = vm.session?.code {
                ShareLink(item: "Join my Spindown game! Code: \(code)") {
                    Label("Share Code", systemImage: "square.and.arrow.up")
                        .font(.system(size: DS.fontSmall, weight: .medium))
                        .foregroundStyle(Color.monarchColor)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(DS.spacingXXL)
        .cardStyle()
    }

    // MARK: - Host Controls

    private var hostControls: some View {
        VStack(alignment: .leading, spacing: DS.spacingM) {
            VStack(alignment: .leading, spacing: DS.spacingXS) {
                Text("HOST CONTROLS")
                    .font(.system(size: DS.fontCaption, weight: .semibold))
                    .foregroundStyle(Color.textMuted)
                Rectangle()
                    .fill(Color.monarchColor.opacity(0.3))
                    .frame(height: 1)
            }

            HStack(spacing: DS.spacingM) {
                Button {
                    Task { await vm.addPlaceholder() }
                } label: {
                    Label("Add Proxy", systemImage: "person.badge.plus")
                        .font(.system(size: DS.fontSmall, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(DS.spacingM)
                        .background(Color.cardBackground)
                        .foregroundStyle(Color.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: DS.radiusSmall))
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.radiusSmall)
                                .strokeBorder(Color.borderDefault, lineWidth: 1)
                        )
                }

                Button {
                    Task { await vm.fillEmptySeats() }
                } label: {
                    Label("Fill with Proxies", systemImage: "person.3.fill")
                        .font(.system(size: DS.fontSmall, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(DS.spacingM)
                        .background(Color.cardBackground)
                        .foregroundStyle(Color.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: DS.radiusSmall))
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.radiusSmall)
                                .strokeBorder(Color.borderDefault, lineWidth: 1)
                        )
                }
            }
        }
    }
}

// MARK: - Flow Layout (horizontal wrapping)

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: ProposedViewSize(width: bounds.width, height: bounds.height), subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxX: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
        }

        return (CGSize(width: maxX, height: y + rowHeight), positions)
    }
}
