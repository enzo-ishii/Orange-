import SwiftUI

/// Decide o que mostrar: abertura → apresentação → login → nome → app.
/// Com sessão, `role` escolhe entre a interface do cliente e a dos adms (Features/Admin).
struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(AppData.self) private var data
    @State private var showSplash = AppConfig.launchScreen == nil

    var body: some View {
        ZStack {
            Brand.background.ignoresSafeArea()
            switch session.state {
            case .loading:
                Color.clear
            case .signedOut:
                if session.hasSeenOnboarding {
                    NavigationStack { PhoneLoginView() }
                } else {
                    OnboardingView()
                }
            case .needsProfile:
                NavigationStack { ProfileSetupView() }
            case .signedIn:
                if session.user?.role.isAdmin == true {
                    AdminTabView()
                } else {
                    CustomerTabView()
                }
            }
            if showSplash {
                SplashView().transition(.opacity).zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: session.state)
        .task {
            await session.restore()
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(.easeOut(duration: 0.4)) { showSplash = false }
        }
        .onChange(of: session.state) { _, state in
            if state == .signedOut { data.reset() }
        }
    }
}
