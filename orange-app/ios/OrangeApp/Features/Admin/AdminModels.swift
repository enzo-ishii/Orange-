import Foundation

// MARK: - Permissões: espelham a matriz do contrato da API. Quem decide é o servidor.
extension Role {
    var label: String {
        switch self { case .owner: "DONO"; case .manager: "GERENTE"; case .staff: "EQUIPE"; case .customer: "CLIENTE" }
    }
    var isManagerOrAbove: Bool { self == .manager || self == .owner }
    var canEditCustomers: Bool { isManagerOrAbove }
    var canManageCatalog: Bool { isManagerOrAbove }   // estoque, cupons, planos
    var canManageTeam: Bool { self == .owner }
    var seesRevenue: Bool { isManagerOrAbove }
}

// MARK: - Respostas (camelCase, dinheiro em centavos, ids string)

struct AdminSummary: Decodable {
    let salesTodayCents: Int?      // null para staff
    let ordersPending: Int
    let pickupsToday: Int
    let openTickets: Int
    let pickups: [AdminOrder]?     // retiradas de hoje (proposto ao back end)
}

struct AdminOrder: Decodable, Identifiable, Hashable {
    enum Status: String, Decodable, CaseIterable {
        case pendingPayment = "pending_payment", paid, picking, readyForPickup = "ready_for_pickup",
             pickedUp = "picked_up", cancelled
        var label: String {
            switch self { case .pendingPayment: "aguardando"; case .paid: "pago"; case .picking: "separando";
                          case .readyForPickup: "pronto"; case .pickedUp: "retirado"; case .cancelled: "cancelado" }
        }
        var next: Status? {
            switch self { case .paid: .picking; case .picking: .readyForPickup; case .readyForPickup: .pickedUp; default: nil }
        }
        var nextAction: String? {
            switch self { case .paid: "Começar a separar"; case .picking: "Pronto pra retirada";
                          case .readyForPickup: "Confirmar retirada"; default: nil }
        }
        var isDone: Bool { self == .readyForPickup || self == .pickedUp }
    }
    let id: String
    let number: String
    let customerName: String
    let summary: String            // "Kit Founders", "4 garrafas"
    let totalCents: Int
    let paymentMethod: String      // pix | card
    let pickupPoint: String
    let pickupUntil: String?
    var status: Status
}
struct AdminOrderList: Decodable { let orders: [AdminOrder] }

struct AdminCustomerRow: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String           // "Founders Nº 0313 · desde nov"
    let state: String              // active | paused | none | support
}
struct AdminCustomerList: Decodable { let customers: [AdminCustomerRow] }

struct AdminCustomerDetail: Decodable {
    let id: String
    let name: String
    let phone: String?
    let email: String?
    let plan: String?
    let subscriptionPaused: Bool
    let walletBalanceCents: Int
    let orders: [AdminOrder]
    let tickets: [AdminTicket]
}
struct AdminCustomerEnvelope: Decodable { let customer: AdminCustomerDetail }

struct AdminTicket: Decodable, Identifiable, Hashable {
    enum Status: String, Codable, CaseIterable {
        case open, inProgress = "in_progress", resolved, closed
        var label: String { switch self { case .open: "aberto"; case .inProgress: "andamento"; case .resolved: "resolvido"; case .closed: "fechado" } }
    }
    let id: String
    let subject: String
    let customerName: String?
    var status: Status
}
struct AdminTicketList: Decodable { let tickets: [AdminTicket] }
struct AdminTicketThread: Decodable {
    struct Message: Decodable, Identifiable, Hashable { let id: String; let author: String; let content: String }
    let ticket: AdminTicket
    let messages: [Message]
}

struct AdminStockItem: Decodable, Identifiable { var id: String { sku }; let sku: String; let name: String; var quantity: Int; let minimum: Int }
struct AdminInventory: Decodable { let items: [AdminStockItem] }

struct AdminCoupon: Decodable, Identifiable { let id: String; let code: String; let percentOff: Int; let uses: Int; let maxUses: Int?; var active: Bool }
struct AdminCouponList: Decodable { let coupons: [AdminCoupon] }
struct AdminNewCoupon: Encodable { var code = ""; var percentOff = 10; var maxUses: Int? = nil }

struct AdminPlan: Decodable, Identifiable { let id: String; let name: String; let priceCents: Int; var active: Bool }
struct AdminPlanList: Decodable { let plans: [AdminPlan] }

struct AdminMember: Decodable, Identifiable { let id: String; let name: String; let phone: String?; var role: Role }
struct AdminTeam: Decodable { let members: [AdminMember] }

extension Int {
    var brl: String { (Double(self) / 100).formatted(.currency(code: "BRL").locale(Locale(identifier: "pt_BR"))) }
}
