import SwiftUI
import AuthenticationServices

@Observable
@MainActor
final class AuthVM {
    var username = ""
    var displayName = ""
    var usernameError: String?
    var isSubmitting = false

    private let authService = AuthService.shared

    var isUsernameValid: Bool {
        let trimmed = username.trimmingCharacters(in: .whitespaces)
        return trimmed.count >= 3
            && trimmed.count <= 20
            && trimmed.range(of: "^[a-zA-Z0-9_]+$", options: .regularExpression) != nil
    }

    var canSubmitProfile: Bool {
        isUsernameValid && !isSubmitting
    }

    // MARK: - Apple Sign In

    func handleAppleSignIn(_ result: Result<ASAuthorization, Error>, appState: AppState) {
        switch result {
        case .success(let auth):
            Task {
                await authService.signInWithApple(authorization: auth)
                await updateAuthState(appState)
            }
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled {
                authService.error = error.localizedDescription
            }
        }
    }

    // MARK: - Google Sign In

    func signInWithGoogle(appState: AppState) {
        // Google Sign-In requires presenting from a view controller.
        // The LoginView calls this after getting the idToken.
    }

    func handleGoogleToken(_ idToken: String, accessToken: String, appState: AppState) {
        Task {
            await authService.signInWithGoogle(idToken: idToken, accessToken: accessToken)
            await updateAuthState(appState)
        }
    }

    // MARK: - Profile Setup

    func submitProfile(appState: AppState) {
        guard canSubmitProfile else { return }
        isSubmitting = true
        usernameError = nil

        Task {
            do {
                try await authService.saveProfile(
                    username: username.trimmingCharacters(in: .whitespaces),
                    displayName: displayName.trimmingCharacters(in: .whitespaces).isEmpty
                        ? username.trimmingCharacters(in: .whitespaces)
                        : displayName.trimmingCharacters(in: .whitespaces)
                )
                appState.authState = .authenticated
            } catch {
                usernameError = error.localizedDescription
            }
            isSubmitting = false
        }
    }

    // MARK: - Session Resume

    func resumeSession(appState: AppState) async {
        await authService.resumeSession(appState: appState)
    }

    // MARK: - Sign Out

    func signOut(appState: AppState) async {
        await authService.signOut(appState: appState)
    }

    // MARK: - Private

    @MainActor
    private func updateAuthState(_ appState: AppState) async {
        if let userId = SupabaseService.shared.currentUserId {
            appState.currentUserID = userId
            let hasProfile = await authService.checkHasUsername(userId: userId)
            appState.authState = hasProfile ? .authenticated : .onboarding
        }
    }
}
