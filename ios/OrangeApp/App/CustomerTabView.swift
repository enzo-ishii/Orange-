import SwiftUI

enum CustomerTab: String, CaseIterable, Identifiable {
    case inicio, mapa, carteira, plano
    var id: String { rawValue }
    var title: String {
        switch self {
        case .inicio: "Início"
        case .mapa: "Mapa"
        case .carteira: "Carteira"
        case .plano: "Plano"
        }
    }
    var icon: String {
        switch self {
        case .inicio: "house.fill"
        case .mapa: "map.fill"
        // Provisório: o antigo é uma prancheta com entalhe no topo e 2 linhas (nenhum SF Symbol é igual).
        case .carteira: "doc.plaintext.fill"
        case .plano: "drop.fill"
        }
    }
}

/// As 4 abas do cliente com a barra flutuante em cápsula do app antigo.
struct CustomerTabView: View {
    @Environment(AppData.self) private var data
    @State private var tab: CustomerTab = Self.initialTab
    @State private var router = Router()

    var body: some View {
        GeometryReader { geo in
            let safeBottom = geo.safeAreaInsets.bottom
            // Base da barra a 22 pt da borda (como no antigo); sem home indicator (iPhone SE), 10 pt.
            let barBottom: CGFloat = safeBottom > 0 ? 22 : 10
            ZStack(alignment: .bottom) {
                Group {
                    switch tab {
                    case .inicio: NavigationStack { HomeView() }
                    case .mapa: MachinesMapView()
                    case .carteira: NavigationStack { WalletView() }
                    case .plano: PlanTabView() // já tem NavigationStack(path:) próprio
                    }
                }
                // O conteúdo termina 4 pt acima do topo da barra (764 pt num 393x852).
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    Color.clear.frame(height: max(0, FloatingTabBar.height + barBottom + 4 - safeBottom))
                }

                bottomLayer(barBottom: barBottom)
            }
        }
        .environment(router)
        .onChange(of: router.requestedTab) { _, new in
            if let new { tab = new; router.requestedTab = nil }
        }
        .task { if data.wallet == nil { await data.loadAll() } }
        .ignoresSafeArea(.keyboard)
    }

    /// Degradê preto (o conteúdo some atrás e embaixo da barra, como no antigo) + barra flutuante.
    /// Medido a partir da borda de baixo da tela, sem padding negativo.
    private func bottomLayer(barBottom: CGFloat) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ZStack(alignment: .bottom) {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.85), location: 0.15),
                    .init(color: .black, location: 0.6)
                ], startPoint: .top, endPoint: .bottom)
                .frame(height: FloatingTabBar.height + barBottom + 4)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                FloatingTabBar(selection: $tab)
                    .padding(.horizontal, 22)
                    .padding(.bottom, barBottom)
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private static var initialTab: CustomerTab {
        switch AppConfig.launchScreen {
        case "mapa": .mapa
        case "carteira": .carteira
        case "plano", "assinatura": .plano
        default: .inicio
        }
    }
}

/// Permite que uma tela peça para trocar de aba (ex.: "Máquinas" na Home abre o Mapa).
@Observable @MainActor
final class Router {
    var requestedTab: CustomerTab?
    func open(_ tab: CustomerTab) { requestedTab = tab }
}

struct FloatingTabBar: View {
    /// Altura total da cápsula: abas de 54 + 4 em cima e embaixo.
    static let height: CGFloat = 62

    @Binding var selection: CustomerTab
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            ForEach(CustomerTab.allCases) { item in
                Button {
                    withAnimation(.spring(duration: 0.35, bounce: 0.25)) { selection = item }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon).font(.system(size: 19, weight: .semibold))
                        Text(item.title).font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(selection == item ? Brand.orange : .white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background {
                        // Cápsula ativa mais escura que a barra, passando ~4 pt para cada lado da coluna.
                        if selection == item {
                            Capsule().fill(Color.black.opacity(0.6))
                                .padding(.horizontal, -4)
                                .matchedGeometryEffect(id: "pill", in: pill)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selection == item ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 10)
        .background {
            // Cinza neutro, mais escuro em cima e mais claro embaixo; material por baixo para um leve desfoque.
            ZStack {
                Capsule().fill(.ultraThinMaterial)
                Capsule().fill(LinearGradient(colors: [Color(hex: 0x202020), Color(hex: 0x2C2C2C)],
                                              startPoint: .top, endPoint: .bottom))
                    .opacity(0.9)
            }
        }
        .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
        .overlay(alignment: .top) {
            // Filete claro de 1 pt no topo.
            Capsule().stroke(Color(hex: 0x393838), lineWidth: 1)
                .mask { LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center) }
                .allowsHitTesting(false)
        }
        .frame(height: Self.height)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
