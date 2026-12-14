import SwiftUI

struct DashboardView: View {
    @Environment(AppState.self) private var appState
    @State private var vm = DashboardVM()
    @State private var showCreateSession = false
    @State private var showJoinSession = false
    @State private var selectedSessionId: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                if vm.isLoading {
                    ProgressView()
                        .tint(Color.textPrimary)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: DS.spacingXXL) {
                            // Custom header
                            dashboardHeader

                            // Quick Actions
                            quickActions

                            // My Sessions
                            if !vm.mySessions.isEmpty {
                                sessionSection(
                                    title: "My Games",
                                    sessions: vm.mySessions
                                )
                            }

                            // Friend Sessions
                            if !vm.friendSessions.isEmpty {
                                sessionSection(
                                    title: "Friend Games",
                                    sessions: vm.friendSessions
                                )
                            }

                            // Empty state
                            if vm.mySessions.isEmpty && vm.friendSessions.isEmpty {
                                emptyState
                            }
                        }
                        .padding(DS.spacingL)
                    }
                }
            }
            .navigationTitle("Back")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationDestination(item: $selectedSessionId) { sessionId in
                SessionRouterView(sessionId: sessionId)
            }
            .sheet(isPresented: $showCreateSession) {
                CreateSessionView { sessionId in
                    showCreateSession = false
                    selectedSessionId = sessionId
                }
            }
            .sheet(isPresented: $showJoinSession) {
                JoinSessionView { sessionId in
                    showJoinSession = false
                    selectedSessionId = sessionId
                }
            }
        }
        .grainOverlay()
        .preferredColorScheme(.dark)
        .onAppear { vm.startObserving() }
        .onDisappear { vm.stopObserving() }
    }

    // MARK: - Dashboard Header

    private var dashboardHeader: some View {
        VStack(alignment: .leading, spacing: DS.spacingS) {
            HStack {
                VStack(alignment: .leading, spacing: DS.spacingXS) {
                    Text("Spindown")
                        .font(DS.fontDisplaySerifBold(size: DS.fontLargeTitle))
                        .foregroundStyle(Color.textPrimary)
                    Text("Life counter for Magic: The Gathering")
                        .font(.system(size: DS.fontSmall))
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
            }

            HStack(spacing: DS.spacingS) {
                NavigationLink {
                    HistoryView()
                } label: {
                    dashboardIconButton(systemName: "list.bullet")
                }
                NavigationLink {
                    FriendsView()
                } label: {
                    dashboardIconButton(systemName: "person.2")
                }
                NavigationLink {
                    SettingsView()
                } label: {
                    dashboardIconButton(systemName: "gearshape")
                }
            }
        }
    }

    private func dashboardIconButton(systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: DS.fontBody))
            .foregroundStyle(Color.textSecondary)
            .frame(width: 40, height: 40)
            .background(Color.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusSmall))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusSmall)
                    .strokeBorder(Color.borderDefault, lineWidth: 1)
            )
    }

    // MARK: - Quick Actions

    private var quickActions: some View {
        HStack(spacing: DS.spacingM) {
            Button {
                showCreateSession = true
            } label: {
                Label("New Game", systemImage: "plus.circle.fill")
                    .font(.system(size: DS.fontBody, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.monarchColor)
                    .foregroundStyle(.black)
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
            }

            Button {
                showJoinSession = true
            } label: {
                Label("Join Game", systemImage: "arrow.right.circle.fill")
                    .font(.system(size: DS.fontBody, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.cardBackground)
                    .foregroundStyle(Color.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.radiusMedium)
                            .strokeBorder(Color.borderDefault, lineWidth: 1)
                    )
            }
        }
    }

    // MARK: - Session Section

    private func sessionSection(title: String, sessions: [GameSession]) -> some View {
        VStack(alignment: .leading, spacing: DS.spacingM) {
            VStack(alignment: .leading, spacing: DS.spacingXS) {
                Text(title)
                    .font(.system(size: DS.fontTitle3, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
                Rectangle()
                    .fill(Color.monarchColor.opacity(0.3))
                    .frame(height: 1)
            }

            ForEach(sessions) { session in
                Button {
                    selectedSessionId = session.id
                } label: {
                    SessionCardView(
                        session: session,
                        format: vm.format(for: session),
                        isCurrentUserHost: session.hostId == appState.currentUserID
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: DS.spacingL) {
            Spacer().frame(height: 60)

            Image(systemName: "die.face.5")
                .font(.system(size: 48))
                .foregroundStyle(Color.textMuted)

            Text("No active games")
                .font(.system(size: DS.fontTitle3, weight: .medium))
                .foregroundStyle(Color.textSecondary)

            Text("Create a new game or join one with a code")
                .font(.system(size: DS.fontBody))
                .foregroundStyle(Color.textMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Session Router

struct SessionRouterView: View {
    let sessionId: String
    @State private var sessionStatus: SessionStatus?
    @State private var joinError: String?

    var body: some View {
        Group {
            switch sessionStatus {
            case .waiting:
                LobbyView(sessionId: sessionId, onStatusChange: { sessionStatus = $0 })
            case .active:
                GameBoardView(sessionId: sessionId)
            case .ended, .none:
                ZStack {
                    Color.appBackground.ignoresSafeArea()
                    if let joinError {
                        VStack(spacing: DS.spacingM) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 32))
                                .foregroundStyle(Color.textMuted)
                            Text(joinError)
                                .foregroundStyle(Color.textSecondary)
                        }
                    } else {
                        ProgressView().tint(Color.textPrimary)
                    }
                }
            }
        }
        .task { await resolveStatus() }
    }

    private func resolveStatus() async {
        do {
            let supa = SupabaseService.shared
            let session = try await supa.fetchSession(sessionId: sessionId)

            // Always call joinSession for waiting sessions — it's idempotent
            // and handles all cases: active player (no-op), left player (reactivate), new player (insert)
            if session.status == .waiting {
                _ = try? await supa.joinSession(sessionId: sessionId)
            }

            sessionStatus = session.status
        } catch {
            joinError = error.localizedDescription
        }
    }
}
