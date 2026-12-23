import SwiftUI

/// Entrada do modo adm. O RootView abre esta view quando `session.user.role.isAdmin`.
struct AdminTabView: View {
    @State private var tab = 0
    @State private var showCustomerApp = false

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { AdminTodayView(goToOrders: { tab = 1 }) }
                .tabItem { Label("Hoje", systemImage: "sun.max") }.tag(0)
            NavigationStack { AdminOrdersView() }
                .tabItem { Label("Pedidos", systemImage: "shippingbox") }.tag(1)
            NavigationStack { AdminCustomersView() }
                .tabItem { Label("Clientes", systemImage: "person.2") }.tag(2)
            NavigationStack { AdminMoreView(showCustomerApp: $showCustomerApp) }
                .tabItem { Label("Mais", systemImage: "ellipsis.circle") }.tag(3)
        }
        .tint(Brand.green)
        .fullScreenCover(isPresented: $showCustomerApp) {
            CustomerTabView()
                .overlay(alignment: .topTrailing) {
                    Button { showCustomerApp = false } label: {
                        Label("Voltar ao adm", systemImage: "arrow.uturn.backward")
                            .font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Brand.green, in: Capsule()).foregroundStyle(.white)
                    }
                    .padding(.trailing, 14).padding(.top, 4)
                }
        }
    }
}
