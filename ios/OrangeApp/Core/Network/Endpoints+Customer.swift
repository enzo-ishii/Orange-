import Foundation

// Rotas do cliente (contrato v1). As do painel adm ficam em Endpoints+Admin.swift.

extension Endpoint {
    // Login por código no WhatsApp
    static func phoneStart(_ phone: String, channel: String = "whatsapp") -> Endpoint {
        Endpoint(.post, "auth/phone/start", body: ["phone": phone, "channel": channel], requiresAuth: false)
    }
    static func phoneVerify(_ phone: String, code: String) -> Endpoint {
        Endpoint(.post, "auth/phone/verify", body: ["phone": phone, "code": code], requiresAuth: false)
    }
    static let logout = Endpoint(.post, "auth/logout")
    static let me = Endpoint(.get, "auth/me")

    // Conta
    struct ProfileUpdate: Encodable { var name: String?; var avatar: String?; var birthDate: String? }
    static func updateProfile(_ update: ProfileUpdate) -> Endpoint { Endpoint(.patch, "me", body: update) }
    struct Consents: Encodable { let version: String; let terms: Bool; let marketing: Bool }
    static func consents(_ c: Consents) -> Endpoint { Endpoint(.put, "me/consents", body: c) }
    /// Consentimento de novidades no WhatsApp (dispara as boas-vindas do bot).
    static func whatsappOptIn(_ accepts: Bool) -> Endpoint { Endpoint(.post, "account/whatsapp", body: ["aceitaNovidades": accepts]) }
    static let exportData = Endpoint(.post, "me/export")
    static let deleteAccount = Endpoint(.delete, "me")

    // Saldo, Founders, máquinas
    static let wallet = Endpoint(.get, "wallet")
    static let walletPass = Endpoint(.get, "wallet/pass")
    static let founders = Endpoint(.get, "founders")
    static let machines = Endpoint(.get, "machines")

    // Planos e assinatura
    static let plans = Endpoint(.get, "plans")
    static let subscription = Endpoint(.get, "subscription")
    struct Subscribe: Encodable { let planId: String; let paymentMethod: String }
    static func subscribe(planId: String, method: PaymentMethod) -> Endpoint {
        Endpoint(.post, "subscription", body: Subscribe(planId: planId, paymentMethod: method.rawValue))
    }
    enum SubscriptionAction: Encodable {
        case pause(months: Int), resume, cancel, change(planId: String), skip
        var path: String {
            switch self {
            case .pause: "pause"
            case .resume: "resume"
            case .cancel: "cancel"
            case .change: "change"
            case .skip: "skip"
            }
        }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: Keys.self)
            switch self {
            case .pause(let m): try c.encode(m, forKey: .months)
            case .change(let id): try c.encode(id, forKey: .planId)
            default: break
            }
        }
        enum Keys: String, CodingKey { case months, planId }
    }
    static func subscriptionAction(_ action: SubscriptionAction) -> Endpoint {
        Endpoint(.post, "subscription/\(action.path)", body: action)
    }

    // Conteúdo
    static let homeContent = Endpoint(.get, "content/home")

    // Suporte
    static let tickets = Endpoint(.get, "support/tickets")
    struct NewTicket: Encodable { let subject: String; let category: String; let message: String }
    static func createTicket(_ t: NewTicket) -> Endpoint { Endpoint(.post, "support/tickets", body: t) }
    static func ticket(_ id: String) -> Endpoint { Endpoint(.get, "support/tickets/\(id)") }
    static func replyTicket(_ id: String, content: String) -> Endpoint {
        Endpoint(.post, "support/tickets/\(id)/messages", body: ["content": content])
    }
}
