import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var authVM = AuthVM()
    @State private var hapticsEnabled: Bool = true
    @State private var showSignOutConfirm = false
    @State private var profile: Profile?

    // Editable profile fields
    @State private var editedUsername: String = ""
    @State private var editedDisplayName: String = ""
    @State private var isSaving = false
    @State private var saveError: String?

    private var hasChanges: Bool {
        guard let profile else { return false }
        return editedDisplayName != (profile.displayName ?? "")
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            List {
                // Profile Section
                Section("Profile") {
                    HStack {
                        Text("Display Name")
                            .foregroundStyle(Color.textSecondary)
                            .frame(width: 110, alignment: .leading)
                        TextField("display name", text: $editedDisplayName)
                            .foregroundStyle(Color.textPrimary)
                    }

                    HStack {
                        Text("Username")
                            .foregroundStyle(Color.textMuted)
                            .frame(width: 110, alignment: .leading)
                        Text(editedUsername)
                            .foregroundStyle(Color.textMuted)
                    }

                    if hasChanges {
                        Button {
                            Task { await saveProfile() }
                        } label: {
                            HStack {
                                Spacer()
                                if isSaving {
                                    ProgressView()
                                        .tint(Color.textPrimary)
                                } else {
                                    Text("Save")
                                        .fontWeight(.semibold)
                                }
                                Spacer()
                            }
                        }
                        .disabled(isSaving)
                    }

                    if let saveError {
                        Text(saveError)
                            .font(.system(size: DS.fontCaption))
                            .foregroundStyle(Color.lifeNegative)
                    }
                }

                // Appearance
                Section("Appearance") {
                    NavigationLink {
                        ThemePickerView()
                    } label: {
                        HStack {
                            Text("Theme")
                                .foregroundStyle(Color.textPrimary)
                            Spacer()
                            HStack(spacing: DS.spacingS) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(ThemeManager.shared.palette.accentPrimary)
                                    .frame(width: 16, height: 16)
                                Text(ThemeManager.shared.currentTheme.displayName)
                                    .font(.system(size: DS.fontSmall))
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                    }
                }

                // Preferences
                Section("Preferences") {
                    Toggle("Haptic Feedback", isOn: $hapticsEnabled)
                        .tint(Color.monarchColor)
                        .onChange(of: hapticsEnabled) { _, newValue in
                            HapticService.shared.isEnabled = newValue
                        }
                }

                // Account
                Section {
                    Button(role: .destructive) {
                        showSignOutConfirm = true
                    } label: {
                        HStack {
                            Spacer()
                            Text("Sign Out")
                            Spacer()
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .listStyle(.insetGrouped)
        }
        .grainOverlay()
        .navigationTitle("Settings")
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear {
            hapticsEnabled = HapticService.shared.isEnabled
        }
        .task {
            if let userId = appState.currentUserID {
                if let p = try? await SupabaseService.shared.fetchProfile(userId: userId) {
                    profile = p
                    editedUsername = p.username ?? ""
                    editedDisplayName = p.displayName ?? ""
                }
            }
        }
        .confirmationDialog("Sign Out", isPresented: $showSignOutConfirm) {
            Button("Sign Out", role: .destructive) {
                Task { await authVM.signOut(appState: appState) }
            }
        } message: {
            Text("Are you sure you want to sign out?")
        }
    }

    private func saveProfile() async {
        guard let userId = appState.currentUserID else { return }
        isSaving = true
        saveError = nil
        do {
            try await SupabaseService.shared.updateProfile(
                userId: userId,
                username: profile?.username ?? editedUsername,
                displayName: editedDisplayName
            )
            profile = try await SupabaseService.shared.fetchProfile(userId: userId)
        } catch {
            saveError = error.localizedDescription
        }
        isSaving = false
    }
}
