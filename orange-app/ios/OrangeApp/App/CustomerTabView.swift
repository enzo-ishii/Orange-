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
        case .carteira: "list.bullet.rectangle.portrait.fill"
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
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .inicio: NavigationStack { HomeView() }
                case .mapa: MachinesMapView()
                case .carteira: NavigationStack { WalletView() }
                case .plano: PlanTabView() // já tem NavigationStack(path:) próprio
                }
            }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 70) }

            FloatingTabBar(selection: $tab)
                .padding(.horizontal, 22)
                .padding(.bottom, 4)
        }
        .environment(router)
        .onChange(of: router.requestedTab) { _, new in
            if let new { tab = new; router.requestedTab = nil }
        }
        .task { if data.wallet == nil { await data.loadAll() } }
        .ignoresSafeArea(.keyboard)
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
    @Binding var selection: CustomerTab
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 4) {
            ForEach(CustomerTab.allCases) { item in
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
