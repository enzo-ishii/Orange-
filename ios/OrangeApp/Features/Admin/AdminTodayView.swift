import SwiftUI

struct AdminTodayView: View {
    var goToOrders: () -> Void
    @Environment(SessionStore.self) private var session
    @State private var state: Loadable<AdminSummary> = .loading
    @State private var scanning = false

    var body: some View {
        AdminScreen(title: "Hoje") {
            AdminStateView(state: state, retry: load) { s in
                LazyVGrid(columns: [.init(), .init()], spacing: 8) {
                    if let cents = s.salesTodayCents, session.user?.role.seesRevenue == true {
                        kpi(cents.brl, "vendas hoje")
                    }
                    kpi("\(s.ordersPending)", "pra separar").onTapGesture(perform: goToOrders)
                    kpi("\(s.pickupsToday)", "retiradas hoje")
                    kpi("\(s.openTickets)", "suporte aberto")
                }
                if let pickups = s.pickups, !pickups.isEmpty {
                    AdminSection(text: "Retirada nos pontos")
                    ForEach(pickups) { o in
                        AdminRow(title: "\(o.customerName) · \(o.summary)",
                                 subtitle: [o.pickupPoint, o.pickupUntil.map { "até \($0)" }].compactMap { $0 }.joined(separator: " · "),
                                 tag: o.status.label, tagDone: o.status.isDone)
                    }
                }
                AdminButton(title: "Ler QR da retirada", green: true) { scanning = true }
                    .padding(.top, 6)
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $scanning, onDismiss: { Task { await load() } }) { AdminPickupView() }
    }

    private func kpi(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.brand(20)).foregroundStyle(Brand.ink).minimumScaleFactor(0.6).lineLimit(1)
            Text(label).font(AdminStyle.mono).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        .background(AdminStyle.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(AdminStyle.line))
    }

    private func load() async {
        do { state = .loaded(try await AdminAPI.send(.adminSummary())) }
        catch { state = .failed(error.adminMessage) }
    }
}
