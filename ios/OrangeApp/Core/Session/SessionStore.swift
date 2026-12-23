import Foundation
import Observation

/// Quem está logado. O RootView decide a interface pelo `user.role`
/// (cliente ou adm), mas quem barra o acesso é sempre o servidor.
@Observable @MainActor
final class SessionStore {
    enum State: Equatable { case loading, signedOut, needsProfile, signedIn }

    private(set) var user: User?
    private(set) var state: State = .loading
    var hasSeenOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasSeenOnboarding, forKey: "orange.onboarding.seen") }
    }

    private let api: APIClient

    init(api: APIClient = .shared) {
        self.api = api
        self.hasSeenOnboarding = UserDefaults.standard.bool(forKey: "orange.onboarding.seen")
    }

    /// Ao abrir o app: se há token, confere com o servidor.
    func restore() async {
        await api.setUnauthenticatedHandler { [weak self] in await self?.signOutLocally() }
        if ProcessInfo.processInfo.arguments.contains("-reset") {
            hasSeenOnboarding = false
            await api.setToken(nil)
        }
        if AppConfig.isDemo, AppConfig.launchScreen != nil, AppConfig.launchScreen != "onboarding" {
            hasSeenOnboarding = true
            _ = try? await verify(phone: DemoBackend.demoPhone, code: "123456")
            return
        }
        guard await api.hasToken else { state = .signedOut; return }
        do {
            let env: UserEnvelope = try await api.send(.me)
            apply(user: env.user, isNew: false)
        } catch let error as APIError where error.code == "offline" {
            state = user == nil ? .signedOut : .signedIn
        } catch {
            state = .signedOut
        }
    }

    func startLogin(phone: String) async throws -> PhoneStartResponse {
        try await api.send(.phoneStart(phone))
    }

    @discardableResult
    func verify(phone: String, code: String) async throws -> Bool {
        let response: VerifyResponse = try await api.send(.phoneVerify(phone, code: code))
        await api.setToken(response.token)
        apply(user: response.user, isNew: response.isNew)
        return response.isNew
    }

    func completeProfile(name: String, avatar: String, birthDate: Date, marketing: Bool) async throws {
        let iso = birthDate.formatted(.iso8601.year().month().day())
        let env: UserEnvelope = try await api.send(.updateProfile(.init(name: name, avatar: avatar, birthDate: iso)))
        let _: Empty = try await api.send(.consents(.init(version: AppConfig.termsVersion, terms: true, marketing: marketing)))
        _ = try? await api.send(.whatsappOptIn(marketing), as: Empty.self)
        apply(user: env.user, isNew: false)
    }

    func update(name: String?, avatar: String?) async throws {
        let env: UserEnvelope = try await api.send(.updateProfile(.init(name: name, avatar: avatar)))
        user = env.user
    }

    func signOut() async {
        _ = try? await api.send(.logout, as: Empty.self)
        await signOutLocally()
    }

    /// Recarrega o usuário (ex.: depois de virar Founder).
    func refreshUser() async {
        if let env: UserEnvelope = try? await api.send(.me) { user = env.user }
    }

    /// Apelido usado pelo módulo adm.
    func logout() async { await signOut() }

    func deleteAccount() async throws {
        let _: Empty = try await api.send(.deleteAccount)
        await signOutLocally()
    }

    func signOutLocally() async {
        await api.setToken(nil)
        user = nil
        state = .signedOut
    }

    private func apply(user: User, isNew: Bool) {
        self.user = user
        state = (isNew || (user.name ?? "").isEmpty) ? .needsProfile : .signedIn
    }
}
