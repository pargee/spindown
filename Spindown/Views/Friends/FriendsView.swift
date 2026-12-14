import SwiftUI
@preconcurrency import Supabase

@Observable
@MainActor
final class FriendsVM {
    private(set) var friends: [FriendWithProfile] = []
    private(set) var pendingReceived: [FriendWithProfile] = []
    private(set) var pendingSent: [FriendWithProfile] = []
    private(set) var isLoading = true
    private(set) var error: String?

    // Search
    var searchQuery = ""
    private(set) var searchResults: [Profile] = []
    private(set) var isSearching = false
    var pendingSentIds: Set<String> = []

    private let supabase = SupabaseService.shared
    private var realtimeChannel: RealtimeChannelV2?
    private var observeTask: Task<Void, Never>?

    struct FriendWithProfile: Identifiable {
        let id: String
        let friendship: Friendship
        let profile: Profile
        let isSender: Bool
    }

    func startObserving() {
        guard let userId = supabase.currentUserId else {
            isLoading = false
            return
        }

        Task {
            await loadFriendships(userId: userId)
        }

        // Realtime subscription
        let channel = supabase.client.realtimeV2.channel("friendships:\(userId)")
        realtimeChannel = channel

        let supa = supabase
        observeTask = Task {
            let changes = await channel.postgresChange(
                AnyAction.self, schema: "public", table: "friendships"
            )
            await channel.subscribe()

            for await _ in changes {
                guard let userId = await supa.currentUserId else { continue }
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    Task { await self.loadFriendships(userId: userId) }
                }
            }
        }
    }

    func stopObserving() {
        observeTask?.cancel()
        observeTask = nil
        if let channel = realtimeChannel {
            Task { await supabase.client.realtimeV2.removeChannel(channel) }
        }
        realtimeChannel = nil
    }

    private func loadFriendships(userId: String) async {
        do {
            let friendships = try await supabase.fetchFriendships(userId: userId)
            await processFriendships(friendships, userId: userId)
            isLoading = false
        } catch {
            self.error = error.localizedDescription
            isLoading = false
        }
    }

    private func processFriendships(_ friendships: [Friendship], userId: String) async {
        var accepted: [FriendWithProfile] = []
        var received: [FriendWithProfile] = []
        var sent: [FriendWithProfile] = []

        for f in friendships {
            let isSender = f.userId == userId
            let otherUserId = isSender ? f.friendId : f.userId

            guard let profile = try? await supabase.fetchProfile(userId: otherUserId) else {
                continue
            }

            let item = FriendWithProfile(
                id: f.id,
                friendship: f,
                profile: profile,
                isSender: isSender
            )

            switch f.status {
            case .accepted:
                accepted.append(item)
            case .pending:
                if isSender { sent.append(item) }
                else { received.append(item) }
            }
        }

        friends = accepted
        pendingReceived = received
        pendingSent = sent
    }

    // MARK: - Actions

    func sendFriendRequest(to userId: String) {
        guard supabase.currentUserId != nil else { return }
        pendingSentIds.insert(userId)
        Task {
            do {
                let result = try await supabase.sendFriendRequest(friendId: userId)
                switch result.action {
                case "already_friends":
                    error = "Already friends"
                    pendingSentIds.remove(userId)
                case "already_pending":
                    break // keep in pendingSentIds
                case "accepted":
                    break // auto-accepted reverse request
                case "sent":
                    break // normal pending state
                default:
                    break
                }
            } catch {
                pendingSentIds.remove(userId)
                self.error = error.localizedDescription
            }
        }
    }

    func acceptRequest(_ friendship: Friendship) {
        Task {
            do {
                try await supabase.updateFriendshipStatus(friendshipId: friendship.id, status: "accepted")
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func removeFriendship(_ friendship: Friendship) {
        Task {
            do {
                try await supabase.deleteFriendship(friendshipId: friendship.id)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func searchUsers(_ query: String) {
        guard query.count >= 2,
              let myId = supabase.currentUserId
        else {
            searchResults = []
            return
        }

        isSearching = true
        Task {
            do {
                searchResults = try await supabase.searchUsers(query: query, excludeUserId: myId)
            } catch {
                searchResults = []
            }
            isSearching = false
        }
    }

    enum FriendStatus {
        case none, friend, pendingSent, pendingReceived
    }

    func friendStatus(for userId: String) -> FriendStatus {
        if friends.contains(where: { $0.profile.id == userId }) { return .friend }
        if pendingSent.contains(where: { $0.profile.id == userId }) || pendingSentIds.contains(userId) { return .pendingSent }
        if pendingReceived.contains(where: { $0.profile.id == userId }) { return .pendingReceived }
        return .none
    }
}

// MARK: - FriendsView

struct FriendsView: View {
    @State private var vm = FriendsVM()
    @State private var showAddFriend = false
    @State private var friendToRemove: FriendsVM.FriendWithProfile?

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            if vm.isLoading {
                ProgressView().tint(Color.textPrimary)
            } else {
                List {
                    // Pending Requests
                    if !vm.pendingReceived.isEmpty {
                        Section("Friend Requests") {
                            ForEach(vm.pendingReceived) { item in
                                friendRequestRow(item)
                            }
                        }
                    }

                    // Friends
                    if !vm.friends.isEmpty {
                        Section("Friends") {
                            ForEach(vm.friends) { item in
                                friendRow(item)
                            }
                        }
                    }

                    // Sent
                    if !vm.pendingSent.isEmpty {
                        Section("Pending") {
                            ForEach(vm.pendingSent) { item in
                                HStack {
                                    Text(item.profile.displayName ?? item.profile.username ?? "User")
                                        .foregroundStyle(Color.textPrimary)
                                    Spacer()
                                    Text("Pending")
                                        .font(.system(size: DS.fontCaption))
                                        .foregroundStyle(Color.textMuted)
                                }
                            }
                        }
                    }

                    // Empty state
                    if vm.friends.isEmpty && vm.pendingReceived.isEmpty && vm.pendingSent.isEmpty {
                        Section {
                            VStack(spacing: DS.spacingM) {
                                Image(systemName: "person.2")
                                    .font(.system(size: 32))
                                    .foregroundStyle(Color.textMuted)
                                Text("No friends yet")
                                    .foregroundStyle(Color.textSecondary)
                                Text("Add friends to invite them to games")
                                    .font(.system(size: DS.fontSmall))
                                    .foregroundStyle(Color.textMuted)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, DS.spacingXXL)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Friends")
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddFriend = true
                } label: {
                    Image(systemName: "person.badge.plus")
                        .foregroundStyle(Color.monarchColor)
                }
            }
        }
        .sheet(isPresented: $showAddFriend) {
            AddFriendSheet(vm: vm)
        }
        .alert("Remove Friend", isPresented: Binding(
            get: { friendToRemove != nil },
            set: { if !$0 { friendToRemove = nil } }
        )) {
            Button("Remove", role: .destructive) {
                if let item = friendToRemove {
                    vm.removeFriendship(item.friendship)
                }
                friendToRemove = nil
            }
            Button("Cancel", role: .cancel) { friendToRemove = nil }
        } message: {
            if let item = friendToRemove {
                Text("Remove \(item.profile.displayName ?? item.profile.username ?? "this friend") from your friends list?")
            }
        }
        .onAppear { vm.startObserving() }
        .onDisappear { vm.stopObserving() }
    }

    private func friendRow(_ item: FriendsVM.FriendWithProfile) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(item.profile.displayName ?? item.profile.username ?? "User")
                    .foregroundStyle(Color.textPrimary)
                if let username = item.profile.username {
                    Text("@\(username)")
                        .font(.system(size: DS.fontCaption))
                        .foregroundStyle(Color.textMuted)
                }
            }
            Spacer()
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                vm.removeFriendship(item.friendship)
            } label: {
                Label("Remove", systemImage: "person.badge.minus")
            }
        }
        .contextMenu {
            Button(role: .destructive) {
                friendToRemove = item
            } label: {
                Label("Remove Friend", systemImage: "person.badge.minus")
            }
        }
    }

    private func friendRequestRow(_ item: FriendsVM.FriendWithProfile) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(item.profile.displayName ?? item.profile.username ?? "User")
                    .foregroundStyle(Color.textPrimary)
                if let username = item.profile.username {
                    Text("@\(username)")
                        .font(.system(size: DS.fontCaption))
                        .foregroundStyle(Color.textMuted)
                }
            }
            Spacer()
            Button("Accept") {
                vm.acceptRequest(item.friendship)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.statusActive)
            .controlSize(.small)

            Button("Decline") {
                vm.removeFriendship(item.friendship)
            }
            .buttonStyle(.bordered)
            .tint(.red)
            .controlSize(.small)
        }
    }
}

// MARK: - Add Friend Sheet

struct AddFriendSheet: View {
    @Environment(\.dismiss) private var dismiss
    let vm: FriendsVM

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                VStack(spacing: DS.spacingL) {
                    // Search bar
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Color.textMuted)
                        TextField("Search by username", text: Binding(
                            get: { vm.searchQuery },
                            set: { newValue in
                                vm.searchQuery = newValue
                                vm.searchUsers(newValue)
                            }
                        ))
                        .foregroundStyle(Color.textPrimary)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    }
                    .padding(DS.spacingM)
                    .background(Color.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                    .padding(.horizontal, DS.spacingL)

                    // Results
                    List(vm.searchResults) { profile in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(profile.displayName ?? profile.username ?? "User")
                                    .foregroundStyle(Color.textPrimary)
                                if let username = profile.username {
                                    Text("@\(username)")
                                        .font(.system(size: DS.fontCaption))
                                        .foregroundStyle(Color.textMuted)
                                }
                            }
                            Spacer()
                            switch vm.friendStatus(for: profile.id) {
                            case .friend:
                                Text("Friends")
                                    .font(.system(size: DS.fontCaption))
                                    .foregroundStyle(Color.textMuted)
                            case .pendingSent:
                                Text("Pending")
                                    .font(.system(size: DS.fontCaption))
                                    .foregroundStyle(Color.textMuted)
                            case .pendingReceived:
                                Text("Respond")
                                    .font(.system(size: DS.fontCaption))
                                    .foregroundStyle(Color.monarchColor)
                            case .none:
                                Button("Add") {
                                    vm.sendFriendRequest(to: profile.id)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(Color.monarchColor)
                                .controlSize(.small)
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Add Friend")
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
