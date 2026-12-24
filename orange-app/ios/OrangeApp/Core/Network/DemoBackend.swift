import Foundation

/// Servidor de mentira para o modo demonstração e para as capturas de tela.
/// Os valores repetem os prints do app antigo; os preços são EXEMPLO (planos não definidos).
actor DemoBackend {
    static let shared = DemoBackend()
    static let demoPhone = "+5561987654321"
    /// Entrar com este número no modo demo abre a interface dos adms (papel owner).
    static let demoAdminPhone = "+5561900000001"

    private let now = Date()
    private func daysAgo(_ d: Double) -> Date { now.addingTimeInterval(-d * 86_400) }
    private func daysAhead(_ d: Double) -> Date { now.addingTimeInterval(d * 86_400) }

    private lazy var user = User(id: "demo-user", name: "Enzo", phone: Self.demoPhone, email: nil,
                                 role: .customer, avatar: "gomo", foundersNumber: nil, createdAt: daysAgo(30))

    private lazy var plans: [Plan] = [
        Plan(id: "mensal", name: "Mensal", subtitle: "4 garrafas de 300 ml por mês, uma por semana", bottles: 4,
             frequency: .monthly, priceCents: 4490, cashbackPercent: 5, highlight: true, available: true),
        Plan(id: "familia", name: "Família", subtitle: "8 garrafas por mês, duas por semana", bottles: 8,
             frequency: .monthly, priceCents: nil, cashbackPercent: 5, highlight: false, available: false),
        Plan(id: "experimentar", name: "Experimentar", subtitle: "2 garrafas, uma vez só", bottles: 2,
             frequency: .once, priceCents: nil, cashbackPercent: 5, highlight: false, available: false),
    ]

    private lazy var subscription: Subscription? = Subscription(
        id: "sub-1", plan: plans[0], status: .active, pickupsUsed: 1, pickupsTotal: 4,
        nextChargeAt: daysAhead(19), paymentMethod: .pixAuto)

    private lazy var entries: [LedgerEntry] = [
        LedgerEntry(id: "e1", kind: .bottleReturn, amountCents: 100, description: "Garrafa devolvida", createdAt: daysAgo(1)),
        LedgerEntry(id: "e2", kind: .credit, amountCents: 225, description: "Cashback · Mensal", createdAt: daysAgo(3)),
        LedgerEntry(id: "e3", kind: .spend, amountCents: -800, description: "Quiosque Asa Norte", createdAt: daysAgo(9)),
        LedgerEntry(id: "e4", kind: .credit, amountCents: 2315, description: "Crédito de boas-vindas", createdAt: daysAgo(20)),
    ]

    private lazy var tickets: [Ticket] = [
        Ticket(id: "t1", subject: "Garrafa sem gelo no Quiosque", category: .produto, status: .resolved,
               lastMessageAt: daysAgo(4), createdAt: daysAgo(5)),
    ]
    private var messages: [String: [TicketMessage]] = [:]

    func respond(to e: Endpoint) async throws -> Data {
        try await Task.sleep(for: .milliseconds(250))
        switch (e.method, e.relativePath) {
        case (.post, "auth/phone/start"):
            return try encode(PhoneStartResponse(channel: "whatsapp", expiresIn: 300, resendIn: 60))
        case (.post, "auth/phone/verify"):
            let code = (try? JSONDecoder().decode([String: String].self, from: e.body ?? Data()))?["code"]
            let body = (try? JSONDecoder().decode([String: String].self, from: e.body ?? Data())) ?? [:]
            guard code == "123456" else { throw APIError(code: "invalid_code", message: "Código incorreto. No modo demonstração use 123456.") }
            if body["phone"] == Self.demoAdminPhone {
                user = User(id: "demo-owner", name: "Enzo", phone: Self.demoAdminPhone, email: nil,
                            role: .owner, avatar: "laranja", foundersNumber: 1, createdAt: daysAgo(90))
            }
            return try encode(VerifyResponse(token: "demo-token", user: user, isNew: false))
        case (.get, "auth/me"):
            return try encode(UserEnvelope(user: user))
        case (.patch, "me"):
            if let body = e.body, let u = try? JSONDecoder().decode([String: String].self, from: body) {
                if let n = u["name"] { user.name = n }
                if let a = u["avatar"] { user.avatar = a }
            }
            return try encode(UserEnvelope(user: user))
        case (_, "auth/logout"), (.put, "me/consents"), (.delete, "me"), (.post, "account/whatsapp"):
            return try encode(Empty())
        case (.post, "me/export"):
            return try encode(UserEnvelope(user: user))
        case (.get, "wallet"):
            return try encode(Wallet(balanceCents: entries.reduce(0) { $0 + $1.amountCents }, entries: entries))
        case (.get, "founders"):
            return try encode(Founders(total: 1000, taken: 312, available: 688))
        case (.get, "machines"):
            return try encode(MachinesEnvelope(machines: [
                Machine(id: "m1", name: "Asa Sul · 405", address: "CLS 405", lat: -15.8150, lng: -47.8963, status: .online, hours: "8h–20h", hasJuice: true, acceptsReturns: true, bottlesAvailable: 12),
                Machine(id: "m2", name: "Quiosque Asa Norte", address: "SCLN 210", lat: -15.7660, lng: -47.8830, status: .online, hours: "7h–20h", hasJuice: true, acceptsReturns: true, bottlesAvailable: 12),
                Machine(id: "m3", name: "UnB · ICC Sul", address: "Campus Darcy Ribeiro", lat: -15.7640, lng: -47.8700, status: .online, hours: "7h–22h", hasJuice: true, acceptsReturns: false, bottlesAvailable: 0),
                Machine(id: "m4", name: "Sudoeste · CLSW 103", address: "CLSW 103", lat: -15.7990, lng: -47.9230, status: .maintenance, hours: "8h–20h", hasJuice: true, acceptsReturns: true, bottlesAvailable: 12),
                Machine(id: "m5", name: "Lago Sul · Gilberto Salomão", address: "SHIS QI 5", lat: -15.8350, lng: -47.8800, status: .offline, hours: "9h–21h", hasJuice: true, acceptsReturns: false, bottlesAvailable: 0),
            ]))
        case (.get, "plans"):
            return try encode(PlansEnvelope(plans: plans))
        case (.get, "subscription"):
            return try encode(SubscriptionEnvelope(subscription: subscription))
        case (.post, "subscription"):
            let req = try JSONDecoder().decode([String: String].self, from: e.body ?? Data())
            let plan = plans.first { $0.id == req["planId"] } ?? plans[0]
            if user.foundersNumber == nil { user.foundersNumber = 313 }
            subscription = Subscription(id: "sub-2", plan: plan, status: .active, pickupsUsed: 0, pickupsTotal: plan.bottles,
                                        nextChargeAt: daysAhead(30), paymentMethod: PaymentMethod(rawValue: req["paymentMethod"] ?? "") ?? .pixAuto)
            return try encode(SubscriptionEnvelope(subscription: subscription))
        case (.post, let path) where path.hasPrefix("subscription/"):
            if let s = subscription {
                let status: Subscription.Status = path.hasSuffix("pause") ? .paused : path.hasSuffix("cancel") ? .cancelled : .active
                subscription = Subscription(id: s.id, plan: s.plan, status: status, pickupsUsed: s.pickupsUsed, pickupsTotal: s.pickupsTotal,
                                            nextChargeAt: status == .cancelled ? nil : s.nextChargeAt, paymentMethod: s.paymentMethod)
            }
            return try encode(SubscriptionEnvelope(subscription: subscription))
        case (.get, "content/home"):
            return try encode(HomeContent(
                news: [
                    NewsItem(id: "n1", tag: "Novo", title: "Suco de laranja com colágeno", body: "Feito no dia, para o seu pós-treino."),
                    NewsItem(id: "n2", tag: "Devolução", title: "Cada garrafa vale R$ 1", body: "Devolva nas máquinas e o valor cai no seu saldo."),
                    NewsItem(id: "n3", tag: "Founders", title: "Restam poucos números", body: "Garanta o seu e trave o preço."),
                ],
                faq: [
                    FAQItem(q: "Posso cancelar quando quiser?", a: "Sim. Em Plano › Cancelar assinatura, sem multa e sem ligar para ninguém."),
                    FAQItem(q: "Quando sou cobrado?", a: "No dia em que você assinou, todo mês. Avisamos 3 dias antes."),
                    FAQItem(q: "E o meu saldo se eu cancelar?", a: "Continua seu e pode ser usado nas máquinas. Ele vale só na Orange."),
                    FAQItem(q: "Quanto tempo o suco dura?", a: "Mantido gelado, consuma até a data impressa na tampa."),
                    FAQItem(q: "Onde retiro?", a: "Nos locais parceiros do Mapa. Não fazemos entrega em casa."),
                ]))
        case (.get, "support/tickets"):
            return try encode(TicketsEnvelope(tickets: tickets))
        case (.post, "support/tickets"):
            let req = try JSONDecoder().decode([String: String].self, from: e.body ?? Data())
            let t = Ticket(id: UUID().uuidString, subject: req["subject"] ?? "", category: Ticket.Category(rawValue: req["category"] ?? "") ?? .outro,
                           status: .open, lastMessageAt: Date(), createdAt: Date())
            tickets.insert(t, at: 0)
            messages[t.id] = [TicketMessage(id: UUID().uuidString, author: .customer, content: req["message"] ?? "", createdAt: Date())]
            return try encode(TicketEnvelope(ticket: t))
        case (.get, let path) where path.hasPrefix("support/tickets/"):
            let id = String(path.dropFirst("support/tickets/".count))
            guard let t = tickets.first(where: { $0.id == id }) else { throw APIError(code: "not_found", message: "Chamado não encontrado.") }
            let list = messages[id] ?? [
                TicketMessage(id: "m1", author: .customer, content: "A garrafa veio sem estar gelada.", createdAt: daysAgo(5)),
                TicketMessage(id: "m2", author: .team, content: "Poxa, desculpa! Creditamos R$ 8,00 no seu saldo.", createdAt: daysAgo(4)),
            ]
            return try encode(TicketDetail(ticket: t, messages: list))
        case (.post, let path) where path.hasPrefix("support/tickets/") && path.hasSuffix("/messages"):
            let id = path.split(separator: "/")[2]
            let content = (try? JSONDecoder().decode([String: String].self, from: e.body ?? Data()))?["content"] ?? ""
            let m = TicketMessage(id: UUID().uuidString, author: .customer, content: content, createdAt: Date())
            messages[String(id), default: []].append(m)
            return try encode(MessageEnvelope(message: m))
        default:
            if let data = try Self.adminResponse(for: e) { return data }
            throw APIError(code: "not_found", message: "Rota sem dados de demonstração: \(e.relativePath)")
        }
    }

    private func encode<T: Encodable>(_ value: T) throws -> Data { try APIClient.encoder.encode(value) }
}
