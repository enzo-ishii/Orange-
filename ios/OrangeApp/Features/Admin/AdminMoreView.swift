import SwiftUI

struct AdminMoreView: View {
    @Binding var showCustomerApp: Bool
    @Environment(SessionStore.self) private var session
    @State private var confirmLogout = false

    private var role: Role { session.user?.role ?? .staff }

    var body: some View {
        AdminScreen(title: "Mais") {
            link("Suporte", "responder chamados") { AdminSupportView() }
            if role.canManageCatalog {
                if AdminFeatures.phase2 {
                    link("Estoque", "garrafas e kits") { AdminInventoryView() }
                    link("Cupons", "criar e pausar") { AdminCouponsView() }
                }
                link("Planos", "ativar e pausar") { AdminPlansView() }
            }
            if role.canManageTeam {
                link("Equipe", "trocar papel de quem trabalha com a gente") { AdminTeamView() }
            }
            AdminButton(title: "Ver o app como cliente") { showCustomerApp = true }.padding(.top, 6)
            Button("Sair", role: .destructive) { confirmLogout = true }
                .frame(maxWidth: .infinity).padding(.vertical, 12)
        }
        .confirmationDialog("Sair da conta?", isPresented: $confirmLogout, titleVisibility: .visible) {
            Button("Sair", role: .destructive) { Task { await session.logout() } }
        }
    }

    private func link<D: View>(_ title: String, _ sub: String, @ViewBuilder _ dest: @escaping () -> D) -> some View {
        NavigationLink { dest().toolbar(.visible, for: .navigationBar) } label: { AdminRow(title: title, subtitle: sub, chevron: true) }
    }
}

// MARK: - Suporte

struct AdminSupportView: View {
    @State private var state: Loadable<[AdminTicket]> = .loading
    var body: some View {
        AdminScreen(title: "Suporte") {
            AdminStateView(state: state, retry: load) { tickets in
                if tickets.isEmpty { AdminSection(text: "Nenhum chamado aberto.") }
                ForEach(tickets) { t in
                    NavigationLink { AdminTicketView(ticketId: t.id) } label: {
                        AdminRow(title: t.subject, subtitle: t.customerName, tag: t.status.label,
                                 tagDone: t.status == .resolved || t.status == .closed)
                    }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
    }
    private func load() async {
        do { state = .loaded((try await AdminAPI.send(.adminTickets(status: nil)) as AdminTicketList).tickets) }
        catch { state = .failed(error.adminMessage) }
    }
}

struct AdminTicketView: View {
    let ticketId: String
    @State private var state: Loadable<AdminTicketThread> = .loading
    @State private var reply = ""
    @State private var resolve = false
    @State private var error: String?

    var body: some View {
        AdminScreen(title: "Chamado") {
            AdminStateView(state: state, retry: load) { t in
                AdminRow(title: t.ticket.subject, subtitle: t.ticket.customerName, tag: t.ticket.status.label)
                ForEach(t.messages) { m in
                    let team = m.author == "team"
                    Text(m.content).font(.subheadline).padding(10)
                        .background(team ? Brand.green : AdminStyle.card, in: RoundedRectangle(cornerRadius: 14))
                        .foregroundStyle(team ? .white : Brand.ink)
                        .frame(maxWidth: .infinity, alignment: team ? .trailing : .leading)
                }
                TextField("Responder", text: $reply, axis: .vertical).lineLimit(2...6)
                    .padding(12).background(AdminStyle.card, in: RoundedRectangle(cornerRadius: 14))
                Toggle("Marcar como resolvido", isOn: $resolve).tint(Brand.green)
                AdminButton(title: "Enviar resposta", green: true) { await send() }.disabled(reply.isEmpty)
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            }
        }
        .toolbar(.visible, for: .navigationBar)
        .task { await load() }
    }
    private func load() async {
        do { state = .loaded(try await AdminAPI.send(.adminTicket(id: ticketId))) }
        catch { state = .failed(error.adminMessage) }
    }
    private func send() async {
        do {
            try await AdminAPI.fire(.adminReply(ticketId: ticketId, content: reply, status: resolve ? .resolved : .inProgress))
            reply = ""; error = nil; await load()
        } catch { self.error = error.adminMessage }
    }
}

// MARK: - Estoque (manager+)

struct AdminInventoryView: View {
    @State private var state: Loadable<[AdminStockItem]> = .loading
    @State private var error: String?
    var body: some View {
        AdminScreen(title: "Estoque") {
            AdminStateView(state: state, retry: load) { items in
                ForEach(items) { item in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(item.name).font(.subheadline)
                            Text(item.quantity <= item.minimum ? "abaixo do mínimo (\(item.minimum))" : "mínimo \(item.minimum)")
                                .font(AdminStyle.mono).foregroundStyle(item.quantity <= item.minimum ? Color.red : Color.secondary)
                        }
                        Spacer()
                        Stepper("\(item.quantity)", onIncrement: { Task { await set(item, item.quantity + 1) } },
                                onDecrement: { Task { await set(item, max(0, item.quantity - 1)) } })
                            .fixedSize()
                    }
                    .padding(12).background(AdminStyle.card, in: RoundedRectangle(cornerRadius: 14))
                }
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            }
        }
        .task { await load() }
    }
    private func load() async {
        do { state = .loaded((try await AdminAPI.send(.adminInventory()) as AdminInventory).items) }
        catch { state = .failed(error.adminMessage) }
    }
    private func set(_ item: AdminStockItem, _ q: Int) async {
        guard case .loaded(var items) = state, let i = items.firstIndex(where: { $0.sku == item.sku }) else { return }
        let old = items[i].quantity
        items[i].quantity = q; state = .loaded(items)            // otimista
        do { try await AdminAPI.fire(.adminSetStock(sku: item.sku, quantity: q)); error = nil }
        catch { items[i].quantity = old; state = .loaded(items); self.error = error.adminMessage }
    }
}

// MARK: - Cupons (manager+)

struct AdminCouponsView: View {
    @State private var state: Loadable<[AdminCoupon]> = .loading
    @State private var new = AdminNewCoupon()
    @State private var error: String?
    var body: some View {
        AdminScreen(title: "Cupons") {
            AdminSection(text: "Novo cupom")
            TextField("CÓDIGO", text: $new.code).textInputAutocapitalization(.characters).autocorrectionDisabled()
                .padding(12).background(AdminStyle.card, in: RoundedRectangle(cornerRadius: 14))
            Stepper("Desconto: \(new.percentOff)%", value: $new.percentOff, in: 5...50, step: 5)
            AdminButton(title: "Criar cupom", green: true) { await create() }.disabled(new.code.count < 3)
            AdminStateView(state: state, retry: load) { coupons in
                AdminSection(text: "Cupons")
                ForEach(coupons) { c in
                    HStack {
                        AdminRow(title: c.code, subtitle: "\(c.percentOff)% · \(c.uses)\(c.maxUses.map { "/\($0)" } ?? "") usos")
                        Toggle("", isOn: Binding(get: { c.active }, set: { v in Task { await toggle(c, v) } }))
                            .labelsHidden().tint(Brand.green)
                    }
                }
            }
            if let error { Text(error).font(.footnote).foregroundStyle(.red) }
        }
        .task { await load() }
    }
    private func load() async {
        do { state = .loaded((try await AdminAPI.send(.adminCoupons()) as AdminCouponList).coupons) }
        catch { state = .failed(error.adminMessage) }
    }
    private func create() async {
        do { try await AdminAPI.fire(.adminCreateCoupon(new)); new = AdminNewCoupon(); error = nil; await load() }
        catch { self.error = error.adminMessage }
    }
    private func toggle(_ c: AdminCoupon, _ v: Bool) async {
        do { try await AdminAPI.fire(.adminSetCoupon(id: c.id, active: v)); await load() }
        catch { self.error = error.adminMessage }
    }
}

// MARK: - Planos (manager+). Preço e criação de plano ficam no painel web por enquanto.

struct AdminPlansView: View {
    @State private var state: Loadable<[AdminPlan]> = .loading
    @State private var error: String?
    var body: some View {
        AdminScreen(title: "Planos") {
            AdminStateView(state: state, retry: load) { plans in
                ForEach(plans) { p in
                    HStack {
                        AdminRow(title: p.name, subtitle: p.priceCents.brl)
                        Toggle("", isOn: Binding(get: { p.active }, set: { v in Task { await toggle(p, v) } }))
                            .labelsHidden().tint(Brand.green)
                    }
                }
            }
            if let error { Text(error).font(.footnote).foregroundStyle(.red) }
        }
        .task { await load() }
    }
    private func load() async {
        do { state = .loaded((try await AdminAPI.send(.adminPlans()) as AdminPlanList).plans) }
        catch { state = .failed(error.adminMessage) }
    }
    private func toggle(_ p: AdminPlan, _ v: Bool) async {
        do { try await AdminAPI.fire(.adminSetPlan(id: p.id, active: v)); await load() }
        catch { self.error = error.adminMessage }
    }
}

// MARK: - Equipe (owner)

struct AdminTeamView: View {
    @Environment(SessionStore.self) private var session
    @State private var state: Loadable<[AdminMember]> = .loading
    @State private var error: String?
    private let roles: [Role] = [.staff, .manager, .owner, .customer]

    var body: some View {
        AdminScreen(title: "Equipe") {
            AdminSection(text: "Pra pôr alguém na equipe, a pessoa cria conta no app e você troca o papel aqui.")
            AdminStateView(state: state, retry: load) { members in
                ForEach(members) { m in
                    HStack {
                        AdminRow(title: m.name, subtitle: m.phone)
                        Menu {
                            ForEach(roles, id: \.self) { r in
                                Button(r == .customer ? "Tirar da equipe" : r.label.capitalized) { Task { await set(m, r) } }
                            }
                        } label: { AdminTag(text: m.role.label, done: true) }
                        .disabled(m.id == session.user?.id)   // não troca o próprio papel
                    }
                }
            }
            if let error { Text(error).font(.footnote).foregroundStyle(.red) }
        }
        .task { await load() }
    }
    private func load() async {
        do { state = .loaded((try await AdminAPI.send(.adminTeam()) as AdminTeam).members) }
        catch { state = .failed(error.adminMessage) }
    }
    private func set(_ m: AdminMember, _ r: Role) async {
        do { try await AdminAPI.fire(.adminSetRole(userId: m.id, r)); error = nil; await load() }
        catch { self.error = error.adminMessage }
    }
}
