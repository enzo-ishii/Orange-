import SwiftUI

/// Perfil e conta: dados, ajuda, privacidade (LGPD) e modo demonstração.
struct ProfileView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var editingName = false
    @State private var newName = ""
    @State private var confirmDelete = false
    @State private var exportText: String?
    @State private var error: String?
    @State private var demo = AppConfig.isDemo

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    AvatarView(avatar: session.user?.avatar, size: 56)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(session.user?.name ?? "").font(.display(22))
                        Text(session.user.map { PhoneFormat.mask(String($0.phone.dropFirst(3))) } ?? "").foregroundStyle(Brand.secondaryText)
                        if let n = session.user?.foundersNumber {
                            Text("Founder Nº \(String(format: "%04d", n))").font(.caption.weight(.semibold)).foregroundStyle(Brand.orange)
                        }
                    }
                }
                .padding(.vertical, 6)
                Button("Editar nome") { newName = session.user?.name ?? ""; editingName = true }
            }

            Section("Ajuda") {
                NavigationLink("Suporte e chamados") { SupportView() }
            }

            Section {
                Link("Termos de Uso", destination: AppConfig.termsURL)
                Link("Política de Privacidade", destination: AppConfig.privacyURL)
                Button("Baixar uma cópia dos meus dados") { Task { await export() } }
                Button("Excluir minha conta", role: .destructive) { confirmDelete = true }
            } header: {
                Text("Privacidade")
            } footer: {
                Text("Dúvidas sobre seus dados: \(AppConfig.privacyEmail)")
            }

            #if DEBUG
            Section("Desenvolvedor") {
                Toggle("Modo demonstração", isOn: $demo)
                    .onChange(of: demo) { _, on in
                        Task {
                            await session.signOut() // revoga o token no servidor antes de trocar de modo
                            AppConfig.isDemo = on
                        }
                    }
            }
            #endif

            Section {
                Button("Sair") { Task { await session.signOut() } }
            } footer: {
                Text("Orange \(AppConfig.appVersion)").frame(maxWidth: .infinity)
            }

            if let error { Text(error).foregroundStyle(Brand.danger) }
        }
        .scrollContentBackground(.hidden)
        .orangeScreen()
        .navigationTitle("Conta")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        .alert("Seu nome", isPresented: $editingName) {
            TextField("Nome", text: $newName)
            Button("Salvar") { Task { try? await session.update(name: newName, avatar: nil) } }
            Button("Cancelar", role: .cancel) {}
        }
        .confirmationDialog("Excluir a conta?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Excluir minha conta", role: .destructive) {
                Task {
                    do { try await session.deleteAccount() } catch { self.error = error.localizedDescription }
                }
            }
        } message: {
            Text("Seus dados pessoais são apagados e o saldo é perdido. Guardamos só o que a lei fiscal exige. Não dá para desfazer.")
        }
        .sheet(item: Binding(get: { exportText.map(ExportFile.init) }, set: { _ in exportText = nil })) { file in
            NavigationStack {
                ScrollView { Text(file.text).font(.footnote.monospaced()).padding() }
                    .toolbar { ShareLink(item: file.text) }
                    .navigationTitle("Meus dados")
            }
        }
    }

    private func export() async {
        do {
            let data: Data = try await APIClient.shared.send(.exportData, as: RawJSON.self).data
            exportText = String(data: data, encoding: .utf8)
        } catch { self.error = error.localizedDescription }
    }
}

private struct ExportFile: Identifiable { let text: String; var id: String { text } }

/// Guarda o JSON cru da exportação (LGPD art. 18) sem precisar de modelo.
struct RawJSON: Decodable {
    let data: Data
    init(from decoder: Decoder) throws {
        let value = try JSONValue(from: decoder)
        data = (try? JSONSerialization.data(withJSONObject: value.any, options: [.prettyPrinted, .sortedKeys])) ?? Data()
    }
}

enum JSONValue: Decodable {
    case string(String), number(Double), bool(Bool), null, array([JSONValue]), object([String: JSONValue])
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSONValue].self) { self = .array(a) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }
    var any: Any {
        switch self {
        case .string(let s): s
        case .number(let n): n
        case .bool(let b): b
        case .null: NSNull()
        case .array(let a): a.map(\.any)
        case .object(let o): o.mapValues(\.any)
        }
    }
}
