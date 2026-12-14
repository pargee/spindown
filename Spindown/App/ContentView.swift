import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @State private var authVM = AuthVM()

    var body: some View {
        Group {
            #if DEBUG
            if let mode = DemoScreenshots.mode {
                DemoScreenshots.view(for: mode)
            } else {
                mainContent
            }
            #else
            mainContent
            #endif
        }
        .preferredColorScheme(.dark)
        .task {
            #if DEBUG
            if DemoScreenshots.mode != nil { return }
            #endif
            await authVM.resumeSession(appState: appState)
        }
    }

    @ViewBuilder
    private var mainContent: some View {
        switch appState.authState {
        case .unauthenticated:
            LoginView()
        case .authenticating:
            ZStack {
                Color.appBackground.ignoresSafeArea()
                ProgressView("Signing in...")
                    .tint(Color.textPrimary)
                    .foregroundStyle(Color.textPrimary)
            }
        case .onboarding:
            SetupView()
        case .authenticated:
            DashboardView()
        }
    }
}

#Preview {
    ContentView()
        .environment(AppState())
}
