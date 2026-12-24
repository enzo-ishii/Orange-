import Foundation
import Observation

/// Dados do cliente carregados da API e compartilhados entre as abas.
/// Cada tela lê daqui; ninguém guarda preço ou plano fixo no código.
@Observable @MainActor
final class AppData {
    var wallet: Wallet?
    var founders: Founders?
    var machines: [Machine] = []
    var plans: [Plan] = []
    var subscription: Subscription?
    var content: HomeContent?
    var tickets: [Ticket] = []
    var error: String?
    var isLoading = false

    private let api: APIClient
    init(api: APIClient = .shared) { self.api = api }

    func loadAll() async {
        isLoading = true
        defer { isLoading = false }
        error = nil
        async let w: Wallet? = load(.wallet)
        async let f: Founders? = load(.founders)
        async let m: MachinesEnvelope? = load(.machines)
        async let p: PlansEnvelope? = load(.plans)
        async let s: SubscriptionEnvelope? = load(.subscription)
        async let c: HomeContent? = load(.homeContent)
        let results = await (w, f, m, p, s, c)
        wallet = results.0 ?? wallet
        founders = results.1 ?? founders
        machines = results.2?.machines ?? machines
        plans = results.3?.plans ?? plans
        if let env = results.4 { subscription = env.subscription }
        content = results.5 ?? content
    }

    func refreshWallet() async { if let w: Wallet = await load(.wallet) { wallet = w } }

    func loadTickets() async {
        if let env: TicketsEnvelope = await load(.tickets) { tickets = env.tickets }
    }

    @discardableResult
    func subscribe(plan: Plan, method: PaymentMethod) async throws -> URL? {
        let env: SubscriptionEnvelope = try await api.send(.subscribe(planId: plan.id, method: method))
        subscription = env.subscription
        return env.checkoutUrl
    }

    func perform(_ action: Endpoint.SubscriptionAction) async throws {
        let env: SubscriptionEnvelope = try await api.send(.subscriptionAction(action))
        subscription = env.subscription
    }

    func createTicket(subject: String, category: Ticket.Category, message: String) async throws {
        let env: TicketEnvelope = try await api.send(.createTicket(.init(subject: subject, category: category.rawValue, message: message)))
        tickets.insert(env.ticket, at: 0)
    }

    func reset() {
        wallet = nil; founders = nil; machines = []; plans = []; subscription = nil; content = nil; tickets = []
    }

    private func load<T: Decodable>(_ endpoint: Endpoint) async -> T? {
        do { return try await api.send(endpoint) } catch {
            self.error = (error as? APIError)?.message ?? APIError.unknown.message
            return nil
        }
    }
}
