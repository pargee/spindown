import AuthenticationServices
@preconcurrency import Supabase
import SwiftUI

@Observable
@MainActor
final class AuthService {
    static let shared = AuthService()

    private(set) var isLoading = false
    var error: String?

    private let supabase = SupabaseService.shared

    private init() {}

    // MARK: - Sign in with Apple

    func signInWithApple(authorization: ASAuthorization) async {
        isLoading = true
        error = nil

        guard let appleCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let identityToken = appleCredential.identityToken,
              let tokenString = String(data: identityToken, encoding: .utf8)
        else {
            error = "Invalid Apple credential"
            isLoading = false
            return
        }

        do {
            let session = try await supabase.client.auth.signInWithIdToken(
                credentials: .init(provider: .apple, idToken: tokenString)
            )
            supabase.setCurrentUser(session.user.id.uuidString)
            await ensureProfile()
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - Sign in with Google

    func signInWithGoogle(idToken: String, accessToken: String) async {
        isLoading = true
        error = nil

        do {
            let session = try await supabase.client.auth.signInWithIdToken(
                credentials: .init(provider: .google, idToken: idToken, accessToken: accessToken)
            )
            supabase.setCurrentUser(session.user.id.uuidString)
            await ensureProfile()
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - Resume Session

    func resumeSession(appState: AppState) async {
        appState.authState = .authenticating

        do {
            let session = try await supabase.client.auth.session
            let userId = session.user.id.uuidString
            supabase.setCurrentUser(userId)
            appState.currentUserID = userId

            let hasProfile = await checkHasUsername(userId: userId)
            appState.authState = hasProfile ? .authenticated : .onboarding
        } catch {
            supabase.setCurrentUser(nil)
            appState.authState = .unauthenticated
        }
    }

    // MARK: - Sign Out

    func signOut(appState: AppState) async {
        do {
            try await supabase.client.auth.signOut()
        } catch {
            // Best-effort logout
        }
        supabase.setCurrentUser(nil)
        appState.authState = .unauthenticated
        appState.currentUserID = nil
    }

    // MARK: - Profile

    private func ensureProfile() async {
        guard let userId = supabase.currentUserId else { return }

        do {
            _ = try await supabase.fetchProfile(userId: userId)
        } catch {
            // Profile doesn't exist, create one
            let newProfile = Profile(id: userId, username: nil, displayName: nil, avatarUrl: nil, createdAt: Date())
            try? await supabase.upsertProfile(newProfile)
        }
    }

    func checkHasUsername(userId: String) async -> Bool {
        do {
            let profile = try await supabase.fetchProfile(userId: userId)
            return profile.username != nil && !(profile.username?.isEmpty ?? true)
        } catch {
            return false
        }
    }

    func saveProfile(username: String, displayName: String) async throws {
        guard let userId = supabase.currentUserId else {
            throw ServiceError.notAuthenticated
        }
        try await supabase.updateProfile(
            userId: userId,
            username: username.lowercased(),
            displayName: displayName
        )
    }
}
