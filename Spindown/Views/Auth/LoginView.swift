import SwiftUI
import AuthenticationServices
import GoogleSignIn

struct LoginView: View {
    @Environment(AppState.self) private var appState
    @State private var authVM = AuthVM()

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            VStack(spacing: DS.spacing3XL) {
                Spacer()

                // Logo & Title
                VStack(spacing: DS.spacingM) {
                    Image(systemName: "die.face.5")
                        .font(.system(size: 64))
                        .foregroundStyle(Color.monarchColor)

                    Text("Spindown")
                        .font(.system(size: DS.fontLargeTitle, weight: .bold))
                        .foregroundStyle(Color.textPrimary)

                    Text("MTG Life Tracker")
                        .font(.system(size: DS.fontBody))
                        .foregroundStyle(Color.textSecondary)
                }

                Spacer()

                // Sign In Buttons
                VStack(spacing: DS.spacingL) {
                    // Sign in with Apple
                    SignInWithAppleButton(.signIn) { request in
                        request.requestedScopes = [.email, .fullName]
                    } onCompletion: { result in
                        authVM.handleAppleSignIn(result, appState: appState)
                    }
                    .signInWithAppleButtonStyle(.white)
                    .frame(height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))

                    // Sign in with Google
                    Button {
                        signInWithGoogle()
                    } label: {
                        HStack(spacing: DS.spacingS) {
                            Image(systemName: "globe")
                                .font(.system(size: 20))
                            Text("Sign in with Google")
                                .font(.system(size: DS.fontBody, weight: .semibold))
                        }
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
                .padding(.horizontal, DS.spacingXXL)

                // Error display
                if let error = AuthService.shared.error {
                    Text(error)
                        .font(.system(size: DS.fontSmall))
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                Spacer()
                    .frame(height: 40)
            }

            // Loading overlay
            if AuthService.shared.isLoading {
                Color.black.opacity(0.4).ignoresSafeArea()
                ProgressView()
                    .tint(Color.textPrimary)
                    .scaleEffect(1.5)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func signInWithGoogle() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootVC = windowScene.windows.first?.rootViewController
        else { return }

        GIDSignIn.sharedInstance.configuration = GIDConfiguration(
            clientID: AppConstants.googleClientId,
            serverClientID: AppConstants.googleWebClientId
        )

        GIDSignIn.sharedInstance.signIn(withPresenting: rootVC) { result, error in
            guard let result, error == nil,
                  let idToken = result.user.idToken?.tokenString
            else {
                if let error {
                    AuthService.shared.error = error.localizedDescription
                }
                return
            }
            let accessToken = result.user.accessToken.tokenString
            authVM.handleGoogleToken(idToken, accessToken: accessToken, appState: appState)
        }
    }
}

#Preview {
    LoginView()
        .environment(AppState())
}
