import Foundation

// Modelos espelham o contrato da API v1 (backend/API-CONTRATO.md). Dinheiro em centavos.

enum Role: String, Codable, Sendable {
    case customer, staff, manager, owner
    var isAdmin: Bool { self != .customer }
}

struct User: Codable, Equatable, Sendable {
    var id: String
    var name: String?
    var phone: String
    var email: String?
    var role: Role
    var avatar: String?
    var foundersNumber: Int?
    var createdAt: Date

    var firstName: String { name?.split(separator: " ").first.map(String.init) ?? "" }
}

struct UserEnvelope: Codable, Sendable { let user: User }

struct PhoneStartResponse: Codable, Sendable {
    let channel: String
    let expiresIn: Int
    let resendIn: Int
}

struct VerifyResponse: Codable, Sendable {
    let token: String
    let user: User
    let isNew: Bool
}

// MARK: Saldo

struct Wallet: Codable, Sendable {
    var balanceCents: Int
    var entries: [LedgerEntry]

    /// Soma do que entrou nos últimos 7 dias ("+ R$ 3,25 esta semana").
    var weekGainCents: Int {
        let weekAgo = Date().addingTimeInterval(-7 * 86_400)
        return entries.filter { $0.createdAt >= weekAgo && $0.amountCents > 0 }.reduce(0) { $0 + $1.amountCents }
    }
}

struct LedgerEntry: Codable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable { case credit, spend, bottleReturn = "bottle_return", adjust }
    let id: String
    let kind: Kind
    let amountCents: Int
    let description: String
    let createdAt: Date

    var kindLabel: String {
        switch kind {
        case .credit: "Cashback"
        case .spend: "Compra"
        case .bottleReturn: "Devolução"
        case .adjust: "Ajuste"
        }
    }
}

// MARK: Founders

struct Founders: Codable, Sendable {
    let total: Int
    let taken: Int
    let available: Int
}

// MARK: Máquinas / pontos de retirada

struct Machine: Codable, Identifiable, Sendable {
    enum Status: String, Codable, Sendable { case online, offline, maintenance }
    let id: String
    let name: String
    let address: String?
    let lat: Double
    let lng: Double
    let status: Status
    var hours: String?
    var hasJuice: Bool?
    var acceptsReturns: Bool?
    var bottlesAvailable: Int?

    var statusLabel: String {
        switch status {
        case .online: "Aberta"
        case .offline: "Fechada"
        case .maintenance: "Em manutenção"
        }
    }
}

struct MachinesEnvelope: Codable, Sendable { let machines: [Machine] }

// MARK: Planos e assinatura (preços sempre da API)

struct Plan: Codable, Identifiable, Hashable, Sendable {
    enum Frequency: String, Codable, Sendable { case monthly, once }
    let id: String
    let name: String
    let subtitle: String
    let bottles: Int
    let frequency: Frequency
    let priceCents: Int?
    let cashbackPercent: Int
    let highlight: Bool
    let available: Bool

    var priceText: String { priceCents.map(Money.format) ?? "Em breve" }
    var perBottleText: String? {
        guard let p = priceCents, bottles > 0 else { return nil }
        return Money.format(p / bottles)
    }
    var frequencyText: String { frequency == .monthly ? "Mensal" : "Uma vez" }
    var periodText: String { frequency == .monthly ? "por mês" : "avulso" }
}

struct PlansEnvelope: Codable, Sendable { let plans: [Plan] }

enum PaymentMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case pixAuto = "pix_auto", card, applePay = "apple_pay"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .pixAuto: "Pix automático"
        case .card: "Cartão de crédito"
        case .applePay: "Apple Pay"
        }
    }
    var icon: String {
        switch self {
        case .pixAuto: "qrcode"
        case .card: "creditcard.fill"
        case .applePay: "apple.logo"
        }
    }
}

struct Subscription: Codable, Sendable {
    enum Status: String, Codable, Sendable { case active, paused, cancelled, pending }
    let id: String
    let plan: Plan
    let status: Status
    let pickupsUsed: Int
    let pickupsTotal: Int
    let nextChargeAt: Date?
    let paymentMethod: PaymentMethod

    var pickupsLeft: Int { max(pickupsTotal - pickupsUsed, 0) }
    var statusLabel: String {
        switch status {
        case .active: "Ativa"
        case .paused: "Pausada"
        case .cancelled: "Cancelada"
        case .pending: "Aguardando pagamento"
        }
    }
}

struct SubscriptionEnvelope: Codable, Sendable {
    let subscription: Subscription?
    var checkoutUrl: URL?
}

// MARK: Conteúdo da Home

struct NewsItem: Codable, Identifiable, Sendable {
    let id: String
    let tag: String
    let title: String
    let body: String
}

struct FAQItem: Codable, Identifiable, Hashable, Sendable {
    var id: String { q }
    let q: String
    let a: String
}

struct HomeContent: Codable, Sendable {
    let news: [NewsItem]
    let faq: [FAQItem]
}

// MARK: Suporte

struct Ticket: Codable, Identifiable, Sendable {
    enum Category: String, Codable, CaseIterable, Identifiable, Sendable {
        case pedido, pagamento, conta, produto, outro
        var id: String { rawValue }
        var label: String { rawValue.capitalized }
    }
    enum Status: String, Codable, Sendable {
        case open, inProgress = "in_progress", resolved, closed
        var label: String {
            switch self {
            case .open: "Aberto"
            case .inProgress: "Em andamento"
            case .resolved: "Resolvido"
            case .closed: "Fechado"
            }
        }
    }
    let id: String
    let subject: String
    let category: Category
    let status: Status
    let lastMessageAt: Date
    let createdAt: Date
}

struct TicketMessage: Codable, Identifiable, Sendable {
    enum Author: String, Codable, Sendable { case customer, team }
    let id: String
    let author: Author
    let content: String
    let createdAt: Date
}

struct TicketsEnvelope: Codable, Sendable { let tickets: [Ticket] }
struct TicketEnvelope: Codable, Sendable { let ticket: Ticket }
struct TicketDetail: Codable, Sendable { let ticket: Ticket; let messages: [TicketMessage] }
struct MessageEnvelope: Codable, Sendable { let message: TicketMessage }

/// Resposta vazia (204).
struct Empty: Codable, Sendable {}
