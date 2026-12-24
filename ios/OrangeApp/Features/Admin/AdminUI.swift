import SwiftUI

/// Ponto único de acesso à API no modo adm (se o APIClient mudar de nome, troca só aqui).
enum AdminAPI {
    static func send<T: Decodable>(_ e: Endpoint) async throws -> T { try await APIClient.shared.send(e) }
    /// Para PATCH/POST cuja resposta não usamos.
    static func fire(_ e: Endpoint) async throws { let _: Empty = try await APIClient.shared.send(e) }
}

/// Pedidos, estoque, cupons e edição de cliente dependem da fase 2 da API.
/// Enquanto for false, essas telas aparecem como "em breve". Ligar quando as rotas existirem.
enum AdminFeatures {
    static var phase2: Bool { AppConfig.isDemo }   // no demo mostra tudo; no real, liga quando a API tiver as rotas
}

struct AdminSoon: View {
    let text: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "hourglass").font(.title2).foregroundStyle(Brand.orange)
            Text("Em breve.").font(.display(24)).foregroundStyle(.white)
            Text(text).font(.subheadline).foregroundStyle(Brand.secondaryText).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 40)
    }
}

/// Visual do modo adm: mesma identidade do app do cliente (fundo escuro com brilho laranja,
/// Fraunces nos títulos, cartões translúcidos). O que separa é o cabeçalho com logo + selo "adm" e o papel.
enum AdminStyle {
    static let card = Brand.card
    static let line = Brand.cardStroke
    /// DM Mono (padrão Orange). Trocar por Font.mono quando ele existir no Theme.
    static func mono(_ size: CGFloat = 12, medium: Bool = false) -> Font {
        .custom(medium ? "DMMono-Medium" : "DMMono-Regular", size: size, relativeTo: .caption)
    }
    static let pending = Brand.orange2
    static let done = Brand.positive
}

/// Estado de carregamento padrão das telas adm.
enum Loadable<T> {
    case loading, loaded(T), failed(String)
    static var notFound: String { "__not_found__" }
}

struct AdminScreen<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    @Environment(SessionStore.self) private var session

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    OrangeLogo(color: Brand.orange, size: 26)
                    Text("adm").font(AdminStyle.mono(11, medium: true))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Brand.orange, in: Capsule()).foregroundStyle(.black)
                    Spacer()
                    Text(session.user?.role.label ?? "")
                        .font(AdminStyle.mono(12)).foregroundStyle(Brand.secondaryText)
                }
                ScreenTitle(text: title + ".").padding(.bottom, 4)
                content
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .orangeScreen()
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct AdminRow: View {
    let title: String
    var subtitle: String? = nil
    var tag: String? = nil
    var tagDone = false
    var chevron = false
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                if let subtitle { Text(subtitle).font(AdminStyle.mono()).foregroundStyle(Brand.secondaryText) }
            }
            Spacer()
            if let tag { AdminTag(text: tag, done: tagDone) }
            if chevron { Image(systemName: "chevron.right").foregroundStyle(Brand.secondaryText) }
        }
        .padding(14)
        .card()
    }
}

struct AdminTag: View {
    let text: String
    var done = false
    var body: some View {
        let c = done ? AdminStyle.done : AdminStyle.pending
        Text(text).font(AdminStyle.mono(10, medium: true))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(c.opacity(0.16), in: Capsule())
            .foregroundStyle(c)
    }
}

/// Botão laranja padrão da Orange; `outline` para ação secundária.
struct AdminButton: View {
    let title: String
    var outline = false
    let action: () async -> Void
    @State private var busy = false
    var body: some View {
        Button { Task { busy = true; await action(); busy = false } } label: {
            ZStack { Text(title).opacity(busy ? 0 : 1); if busy { ProgressView().tint(.black) } }
        }
        .buttonStyle(outline ? .outline : .primary)
        .disabled(busy)
    }
}

/// Campo de texto no mesmo estilo dos cartões.
struct AdminField: View {
    let placeholder: String
    @Binding var text: String
    var axis: Axis = .horizontal
    var body: some View {
        TextField(placeholder, text: $text, axis: axis)
            .foregroundStyle(.white).tint(Brand.orange)
            .autocorrectionDisabled()
            .padding(14).card(radius: 14)
    }
}

struct AdminSection: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 20, weight: .semibold)).foregroundStyle(.white).padding(.top, 10)
    }
}

/// Texto de apoio (lista vazia, dica).
struct AdminNote: View {
    let text: String
    var body: some View { Text(text).font(.subheadline).foregroundStyle(Brand.secondaryText).padding(.top, 4) }
}

struct AdminStateView<T, C: View>: View {
    let state: Loadable<T>
    let retry: () async -> Void
    @ViewBuilder var content: (T) -> C
    var body: some View {
        switch state {
        case .loading: ProgressView().tint(Brand.orange).frame(maxWidth: .infinity).padding(.top, 40)
        case .failed(let msg) where msg == Loadable<T>.notFound:
            AdminSoon(text: "Essa parte ainda está sendo ligada no servidor.")
        case .failed(let msg):
            VStack(spacing: 10) {
                Text(msg).font(.subheadline).foregroundStyle(.white).multilineTextAlignment(.center)
                Button("Tentar de novo") { Task { await retry() } }.tint(Brand.orange)
            }.frame(maxWidth: .infinity).padding(.top, 40)
        case .loaded(let v): content(v)
        }
    }
}

extension Error {
    /// A API manda `message` em português pronta pra tela; o APIClient deve expor isso em localizedDescription.
    /// Rota que ainda não existe (404/not_found) vira "em breve" em vez de erro.
    var adminMessage: String {
        if let api = self as? APIError, api.code == "not_found" { return Loadable<Int>.notFound }
        return localizedDescription
    }
}
