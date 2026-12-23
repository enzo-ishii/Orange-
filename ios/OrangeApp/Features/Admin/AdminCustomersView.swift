import SwiftUI

struct AdminCustomersView: View {
    @State private var query = ""
    @State private var state: Loadable<[AdminCustomerRow]> = .loading

    var body: some View {
        AdminScreen(title: "Clientes") {
            TextField("Buscar nome, telefone ou e-mail", text: $query)
                .padding(12).background(AdminStyle.card, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(AdminStyle.line))
                .autocorrectionDisabled()
            AdminStateView(state: state, retry: load) { rows in
                if rows.isEmpty { AdminSection(text: "Ninguém encontrado.") }
                ForEach(rows) { c in
                    NavigationLink(value: c) {
                        AdminRow(title: c.name, subtitle: c.subtitle, tag: stateLabel(c.state), tagDone: c.state == "active")
                    }
                }
            }
        }
        .navigationDestination(for: AdminCustomerRow.self) { AdminCustomerDetailView(id: $0.id) }
        .task(id: query) {
            try? await Task.sleep(for: .milliseconds(350))   // espera parar de digitar
            guard !Task.isCancelled else { return }
            await load()
        }
    }

    private func stateLabel(_ s: String) -> String {
        ["active": "ativa", "paused": "pausada", "none": "sem plano", "support": "suporte"][s] ?? s
    }
    private func load() async {
        do { state = .loaded((try await AdminAPI.send(.adminCustomers(query: query)) as AdminCustomerList).customers) }
        catch { state = .failed(error.adminMessage) }
    }
}

struct AdminCustomerDetailView: View {
    let id: String
    @Environment(SessionStore.self) private var session
    @State private var state: Loadable<AdminCustomerDetail> = .loading
    @State private var error: String?

    var body: some View {
        AdminScreen(title: "Cliente") {
            AdminStateView(state: state, retry: load) { c in
                AdminRow(title: c.name, subtitle: [c.phone, c.email].compactMap { $0 }.joined(separator: " · "))
                AdminRow(title: c.plan ?? "Sem plano", subtitle: "Cashback \(c.walletBalanceCents.brl)",
                         tag: c.plan == nil ? nil : (c.subscriptionPaused ? "pausada" : "ativa"), tagDone: !c.subscriptionPaused)
                if AdminFeatures.phase2, c.plan != nil, session.user?.role.canEditCustomers == true {
                    AdminButton(title: c.subscriptionPaused ? "Reativar plano" : "Pausar plano") {
                        await togglePause(c)
                    }
                }
                if !c.orders.isEmpty {
                    AdminSection(text: "Pedidos")
                    ForEach(c.orders) { o in
                        AdminRow(title: "#\(o.number) · \(o.summary)", subtitle: o.totalCents.brl, tag: o.status.label, tagDone: o.status.isDone)
                    }
                }
                if !c.tickets.isEmpty {
                    AdminSection(text: "Chamados")
                    ForEach(c.tickets) { t in
                        NavigationLink { AdminTicketView(ticketId: t.id) } label: {
                            AdminRow(title: t.subject, tag: t.status.label, tagDone: t.status == .resolved || t.status == .closed, chevron: true)
                        }
                    }
                }
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            }
        }
        .toolbar(.visible, for: .navigationBar)
        .task { await load() }
    }

    private func load() async {
        do { state = .loaded((try await AdminAPI.send(.adminCustomer(id: id)) as AdminCustomerEnvelope).customer) }
        catch { state = .failed(error.adminMessage) }
    }
    private func togglePause(_ c: AdminCustomerDetail) async {
        do { try await AdminAPI.fire(.adminPauseSubscription(customerId: c.id, paused: !c.subscriptionPaused)); await load() }
        catch { self.error = error.adminMessage }
    }
}
