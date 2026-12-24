import SwiftUI

struct AdminOrdersView: View {
    @State private var filter: AdminOrder.Status? = .paid
    @State private var query = ""
    @State private var state: Loadable<[AdminOrder]> = .loading
    private let filters: [(String, AdminOrder.Status?)] = [("Pagos", .paid), ("Separando", .picking), ("Prontos", .readyForPickup), ("Todos", nil)]

    var body: some View {
        AdminScreen(title: "Pedidos") {
          if !AdminFeatures.phase2 {
            AdminSoon(text: "Aqui a equipe vai achar o pedido pelo nome, celular ou número e confirmar a retirada.")
          } else {
            AdminField(placeholder: "Nome, celular ou nº do pedido", text: $query)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(filters, id: \.0) { name, status in
                        Button(name) { filter = status }
                            .font(AdminStyle.mono()).padding(.horizontal, 10).padding(.vertical, 6)
                            .background(filter == status ? Brand.orange : AdminStyle.card, in: Capsule())
                            .overlay(Capsule().stroke(AdminStyle.line))
                            .foregroundStyle(filter == status ? Color.black : Color.white)
                    }
                }
            }
            AdminStateView(state: state, retry: load) { orders in
                if orders.isEmpty { AdminNote(text: "Nada por aqui agora.") }
                ForEach(orders) { o in
                    NavigationLink(value: o) {
                        AdminRow(title: "#\(o.number) · \(o.customerName)",
                                 subtitle: "\(o.summary) · \(o.totalCents.brl) · \(o.paymentMethod == "pix" ? "Pix" : "cartão")",
                                 tag: o.status.label, tagDone: o.status.isDone)
                    }
                }
            }
          }
        }
        .navigationDestination(for: AdminOrder.self) { AdminOrderDetail(order: $0) }
        .task(id: "\(filter?.rawValue ?? "all")|\(query)") {
            try? await Task.sleep(for: .milliseconds(300))   // espera parar de digitar
            guard !Task.isCancelled, AdminFeatures.phase2 else { return }
            await load()
        }
        .refreshable { await load() }
    }

    private func load() async {
        state = .loading
        do { state = .loaded((try await AdminAPI.send(.adminOrders(status: query.isEmpty ? filter : nil, query: query)) as AdminOrderList).orders) }
        catch { state = .failed(error.adminMessage) }
    }
}

struct AdminOrderDetail: View {
    @State var order: AdminOrder
    @State private var error: String?
    @State private var confirmCancel = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AdminScreen(title: "#\(order.number)") {
            AdminRow(title: order.customerName, subtitle: order.summary, tag: order.status.label, tagDone: order.status.isDone)
            AdminRow(title: "Retirada", subtitle: [order.pickupPoint, order.pickupUntil.map { "até \($0)" }].compactMap { $0 }.joined(separator: " · "))
            AdminRow(title: order.totalCents.brl, subtitle: order.paymentMethod == "pix" ? "Pix" : "cartão")
            if let next = order.status.next, let action = order.status.nextAction {
                AdminButton(title: action) { await set(next) }.padding(.top, 6)
            }
            if order.status != .cancelled && order.status != .pickedUp {
                Button("Cancelar pedido", role: .destructive) { confirmCancel = true }
                    .frame(maxWidth: .infinity).padding(.top, 4)
            }
            if let error { Text(error).font(.footnote).foregroundStyle(Brand.danger) }
        }
        .toolbar(.visible, for: .navigationBar)
        .confirmationDialog("Cancelar o pedido #\(order.number)?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancelar pedido", role: .destructive) { Task { await set(.cancelled) } }
        }
    }

    private func set(_ s: AdminOrder.Status) async {
        do { try await AdminAPI.fire(.adminSetOrderStatus(id: order.id, s)); order.status = s; error = nil }
        catch { self.error = error.adminMessage }
    }
}
