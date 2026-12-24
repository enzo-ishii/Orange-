import SwiftUI

enum AdminTab: String, CaseIterable, Identifiable {
    case hoje, pedidos, clientes, mais
    var id: String { rawValue }
    var title: String {
        switch self { case .hoje: "Hoje"; case .pedidos: "Pedidos"; case .clientes: "Clientes"; case .mais: "Mais" }
    }
    var icon: String {
        switch self { case .hoje: "sun.max.fill"; case .pedidos: "shippingbox.fill"; case .clientes: "person.2.fill"; case .mais: "ellipsis" }
    }
}

/// Entrada do modo adm. O RootView abre esta view quando `session.user.role.isAdmin`.
/// Mesma barra flutuante em cápsula do app do cliente (FloatingTabBar), com as abas da equipe.
struct AdminTabView: View {
    @State private var tab: AdminTab = .hoje
    @State private var showCustomerApp = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .hoje: NavigationStack { AdminTodayView(goToOrders: { tab = .pedidos }) }
                case .pedidos: NavigationStack { AdminOrdersView() }
                case .clientes: NavigationStack { AdminCustomersView() }
                case .mais: NavigationStack { AdminMoreView(showCustomerApp: $showCustomerApp) }
                }
            }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 70) }

            AdminTabBar(selection: $tab)
                .padding(.horizontal, 22)
                .padding(.bottom, 4)
        }
        .ignoresSafeArea(.keyboard)
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $showCustomerApp) {
            CustomerTabView()
                .overlay(alignment: .topLeading) {
                    // No canto esquerdo para não cobrir o avatar do cliente (canto direito).
                    Button { showCustomerApp = false } label: {
                        Label("Voltar ao adm", systemImage: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(Brand.orange, in: Capsule()).foregroundStyle(.black)
                    }
                    .padding(.leading, 14).padding(.top, 4)
                }
        }
    }
}

/// Cópia da FloatingTabBar do cliente para as abas adm (mesmo visual).
struct AdminTabBar: View {
    @Binding var selection: AdminTab
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AdminTab.allCases) { item in
                Button {
                    withAnimation(.spring(duration: 0.35, bounce: 0.25)) { selection = item }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon).font(.system(size: 19, weight: .semibold))
                        Text(item.title).font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(selection == item ? Brand.orange : .white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background {
                        if selection == item {
                            Capsule().fill(Brand.orange.opacity(0.22)).matchedGeometryEffect(id: "pill", in: pill)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selection == item ? .isSelected : [])
            }
        }
        .padding(5)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.1)))
        .shadow(color: .black.opacity(0.5), radius: 18, y: 8)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
