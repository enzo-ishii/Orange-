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
            Image(systemName: "hourglass").font(.title2).foregroundStyle(Brand.green)
            Text("Em breve").font(.display(22)).foregroundStyle(Brand.ink)
            Text(text).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 40)
    }
}

/// Visual do modo adm: creme + topo verde, de propósito diferente do app do cliente (preto/laranja).
enum AdminStyle {
    static let bg = Brand.cream
    static let header = Brand.green
    static let card = Color.white
    static let line = Brand.ink.opacity(0.1)
    static let mono = Font.system(.caption, design: .monospaced)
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
            VStack(alignment: .leading, spacing: 10) { content }
                .padding(14)
        }
        .background(AdminStyle.bg)
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(session.user?.role.label ?? "")
                    .font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(1)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Brand.orange, in: Capsule()).foregroundStyle(Brand.ink)
                Text(title).font(.display(26)).foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 14)
            .background(AdminStyle.header)
        }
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
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline).foregroundStyle(Brand.ink)
                if let subtitle { Text(subtitle).font(AdminStyle.mono).foregroundStyle(.secondary) }
            }
            Spacer()
            if let tag { AdminTag(text: tag, done: tagDone) }
            if chevron { Image(systemName: "chevron.right").foregroundStyle(.secondary) }
        }
        .padding(12)
        .background(AdminStyle.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(AdminStyle.line))
    }
}

struct AdminTag: View {
    let text: String
    var done = false
    var body: some View {
        Text(text).font(.system(size: 10, weight: .medium, design: .monospaced))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(done ? Color(red: 0.84, green: 0.91, blue: 0.87) : Color(red: 1, green: 0.89, blue: 0.8), in: Capsule())
            .foregroundStyle(done ? Brand.green : Color(red: 0.64, green: 0.25, blue: 0))
    }
}

struct AdminButton: View {
    let title: String
    var green = false
    let action: () async -> Void
    @State private var busy = false
    var body: some View {
        Button { Task { busy = true; await action(); busy = false } } label: {
            ZStack { Text(title).opacity(busy ? 0 : 1); if busy { ProgressView() } }
                .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(green ? Brand.green : Brand.orange, in: RoundedRectangle(cornerRadius: 14))
                .foregroundStyle(green ? .white : Brand.ink)
        }
        .disabled(busy)
    }
}

struct AdminSection: View {
    let text: String
    var body: some View { Text(text).font(AdminStyle.mono).foregroundStyle(.secondary).padding(.top, 8) }
}

struct AdminStateView<T, C: View>: View {
    let state: Loadable<T>
    let retry: () async -> Void
    @ViewBuilder var content: (T) -> C
    var body: some View {
        switch state {
        case .loading: ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
        case .failed(let msg) where msg == Loadable<T>.notFound:
            AdminSoon(text: "Essa parte ainda está sendo ligada no servidor.")
        case .failed(let msg):
            VStack(spacing: 10) {
                Text(msg).font(.subheadline).multilineTextAlignment(.center)
                Button("Tentar de novo") { Task { await retry() } }.tint(Brand.green)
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
