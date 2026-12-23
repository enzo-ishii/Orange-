import Foundation

/// Rotas do modo adm, conforme /mnt/project-files/backend/API-CONTRATO.md (prefixo /api já no baseURL).
/// A API confere o papel em toda rota /admin: o app só esconde o que a pessoa não pode usar.
extension Endpoint {
    static func adminSummary() -> Endpoint { .init(method: .get, path: "/admin/summary", body: nil) }

    // Pedidos e retirada (staff+). A retirada é confirmada no detalhe do pedido (sem QR).
    /// `q` busca por nome, celular ou número do pedido (é assim que a equipe acha o pedido na retirada).
    static func adminOrders(status: AdminOrder.Status?, query: String = "") -> Endpoint {
        var items: [URLQueryItem] = []
        if let status { items.append(.init(name: "status", value: status.rawValue)) }
        if !query.isEmpty { items.append(.init(name: "q", value: query)) }
        return .init(method: .get, path: "/admin/orders", query: items)
    }
    static func adminSetOrderStatus(id: String, _ status: AdminOrder.Status) -> Endpoint {
        .init(method: .patch, path: "/admin/orders/\(id)", body: AdminJSON.encode(["status": status.rawValue]))
    }

    // Clientes (staff lê, manager+ altera)
    static func adminCustomers(query: String) -> Endpoint {
        .init(method: .get, path: "/admin/customers", query: [URLQueryItem(name: "q", value: query)])
    }
    static func adminCustomer(id: String) -> Endpoint { .init(method: .get, path: "/admin/customers/\(id)", body: nil) }
    static func adminPauseSubscription(customerId: String, paused: Bool) -> Endpoint {
        .init(method: .patch, path: "/admin/customers/\(customerId)", body: AdminJSON.encode(["subscriptionPaused": paused]))
    }

    // Suporte (staff+)
    static func adminTickets(status: AdminTicket.Status?) -> Endpoint {
        .init(method: .get, path: "/admin/support/tickets", query: status.map { [URLQueryItem(name: "status", value: $0.rawValue)] } ?? [])
    }
    static func adminTicket(id: String) -> Endpoint { .init(method: .get, path: "/admin/support/tickets/\(id)", body: nil) }
    static func adminReply(ticketId: String, content: String, status: AdminTicket.Status?) -> Endpoint {
        .init(method: .post, path: "/admin/support/tickets/\(ticketId)/reply",
              body: AdminJSON.encode(AdminReply(content: content, status: status)))
    }

    // Estoque, cupons e planos (manager+)
    static func adminInventory() -> Endpoint { .init(method: .get, path: "/admin/inventory", body: nil) }
    static func adminSetStock(sku: String, quantity: Int) -> Endpoint {
        .init(method: .patch, path: "/admin/inventory/\(sku)", body: AdminJSON.encode(["quantity": quantity]))
    }
    static func adminCoupons() -> Endpoint { .init(method: .get, path: "/admin/coupons", body: nil) }
    static func adminCreateCoupon(_ c: AdminNewCoupon) -> Endpoint {
        .init(method: .post, path: "/admin/coupons", body: AdminJSON.encode(c))
    }
    static func adminSetCoupon(id: String, active: Bool) -> Endpoint {
        .init(method: .patch, path: "/admin/coupons/\(id)", body: AdminJSON.encode(["active": active]))
    }
    static func adminPlans() -> Endpoint { .init(method: .get, path: "/admin/plans", body: nil) }
    static func adminSetPlan(id: String, active: Bool) -> Endpoint {
        .init(method: .patch, path: "/admin/plans/\(id)", body: AdminJSON.encode(["active": active]))
    }

    // Equipe (owner)
    static func adminTeam() -> Endpoint { .init(method: .get, path: "/admin/team", body: nil) }
    static func adminSetRole(userId: String, _ role: Role) -> Endpoint {
        .init(method: .patch, path: "/admin/team/\(userId)", body: AdminJSON.encode(["role": role.rawValue]))
    }
}

private struct AdminReply: Encodable { let content: String; let status: AdminTicket.Status? }

enum AdminJSON {
    static func encode<T: Encodable>(_ v: T) -> Data? { try? JSONEncoder().encode(v) }
}
