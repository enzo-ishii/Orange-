import SwiftUI

/// Passo 3 (só conta nova): nome, avatar, data de nascimento e aceite dos termos.
/// Menores de 16 anos são bloqueados (parecer jurídico).
struct ProfileSetupView: View {
    @Environment(SessionStore.self) private var session
    @State private var name = ""
    @State private var avatar = "gomo"
    @State private var birthDate = Calendar.current.date(byAdding: .year, value: -20, to: Date())!
    @State private var acceptedTerms = false
    @State private var marketing = false
    @State private var error: String?
    @State private var isSaving = false

    private var age: Int { Calendar.current.dateComponents([.year], from: birthDate, to: Date()).year ?? 0 }
    private var canContinue: Bool { name.trimmingCharacters(in: .whitespaces).count >= 2 && acceptedTerms && age >= AppConfig.minimumAge }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Como podemos\nte chamar?").font(.display(34)).padding(.top, 24)

                TextField("Seu nome", text: $name)
                    .textContentType(.givenName).font(.system(size: 20, weight: .medium))
                    .padding(.horizontal, 16).frame(height: 58).card(radius: 14)

                Text("Escolha seu avatar").font(.headline)
                HStack(spacing: 16) {
                    avatarOption("gomo", label: "Gomo")
                    avatarOption("laranja", label: "Laranja")
                }

                DatePicker("Data de nascimento", selection: $birthDate, in: ...Date(), displayedComponents: .date)
                    .padding(16).card(radius: 14)
                if age < AppConfig.minimumAge {
                    Text("A Orange é para maiores de 16 anos.").font(.footnote).foregroundStyle(Brand.danger)
                }

                Toggle(isOn: $acceptedTerms) {
                    Text(LegalText.markdown("Li e aceito os"))
                        .font(.subheadline)
                }
                .toggleStyle(CheckboxStyle())
                Toggle(isOn: $marketing) {
                    Text("Quero receber novidades da Orange no WhatsApp (opcional).").font(.subheadline)
                }
                .toggleStyle(CheckboxStyle())

                if let error { Text(error).font(.footnote).foregroundStyle(Brand.danger) }

                Button {
                    Task { await save() }
                } label: {
                    if isSaving { ProgressView().tint(.black) } else { Text("Continuar") }
                }
                .buttonStyle(.primary).disabled(!canContinue || isSaving).opacity(canContinue ? 1 : 0.5)
            }
            .padding(.horizontal, 24)
        }
        .orangeScreen()
    }

    private func avatarOption(_ id: String, label: String) -> some View {
        Button { avatar = id } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle().fill(id == "gomo" ? Brand.orange : Brand.cream)
                    OrangeLogo(color: id == "gomo" ? .black : Brand.orange, size: 40)
                }
                .frame(width: 76, height: 76)
                .overlay(Circle().stroke(avatar == id ? Brand.orange : .clear, lineWidth: 3).padding(-5))
                Text(label).font(.footnote).foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(avatar == id ? .isSelected : [])
    }

    private func save() async {
        isSaving = true; error = nil
        defer { isSaving = false }
        do {
            try await session.completeProfile(name: name.trimmingCharacters(in: .whitespaces), avatar: avatar, birthDate: birthDate, marketing: marketing)
        } catch { self.error = error.localizedDescription }
    }
}

struct CheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                .font(.title3).foregroundStyle(configuration.isOn ? Brand.orange : Brand.secondaryText)
                .onTapGesture { configuration.isOn.toggle() }
            configuration.label.tint(Brand.orange)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "marcado" : "desmarcado")
        .accessibilityAction { configuration.isOn.toggle() }
    }
}

enum LegalText {
    /// "<prefixo> Termos de Uso e a Política de Privacidade." com links clicáveis.
    static func markdown(_ prefix: String) -> AttributedString {
        let md = "\(prefix) [Termos de Uso](\(AppConfig.termsURL.absoluteString)) e a [Política de Privacidade](\(AppConfig.privacyURL.absoluteString))."
        return (try? AttributedString(markdown: md)) ?? AttributedString(md)
    }
}
