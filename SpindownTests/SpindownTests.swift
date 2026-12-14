import Testing
@testable import Spindown

@Test func appStateDefaultsToUnauthenticated() {
    let state = AppState()
    #expect(state.authState == .unauthenticated)
    #expect(state.currentUserID == nil)
}
