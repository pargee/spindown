import SwiftUI

enum AuthState {
    case unauthenticated
    case authenticating
    case onboarding
    case authenticated
}

@Observable
final class AppState {
    var authState: AuthState = .unauthenticated
    var currentUserID: String?
}
