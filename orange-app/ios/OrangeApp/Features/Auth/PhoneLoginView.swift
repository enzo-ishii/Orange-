import SwiftUI

/// Passo 1 do login: celular. O código chega no WhatsApp (SMS só como reserva).
struct PhoneLoginView: View {
    @Environment(SessionStore.self) private var session
    @State private var digits = ""
    @State private var isSending = false
    @State private var error: String?
    @State private var pending: PendingCode?
    @State private var demoOn = AppConfig.isDemo
    @FocusState private var focused: Bool

    struct PendingCode: Hashable { let phone: String; let resendIn: Int }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            OrangeLogo(color: Brand.cream, size: 48).padding(.top, 30)
            Text("Qual é o seu\ncelular?").font(.display(34))
            Text("Vamos mandar um código de 6 dígitos no seu WhatsApp.")
                .foregroundStyle(Brand.secondaryText)

            HStack(spacing: 10) {
                Text("🇧🇷 +55").font(.system(size: 20, weight: .medium))
                    .padding(.horizontal, 14).frame(height: 58).card(radius: 14)
                TextField("(61) 98765-4321", text: Binding(get: { PhoneFormat.mask(digits) }, set: { digits = PhoneFormat.digits($0) }))
                    .keyboardType(.numberPad).textContentType(.telephoneNumber)
                    .font(.system(size: 20, weight: .medium))
                    .focused($focused)
                    .padding(.horizontal, 16).frame(height: 58).card(radius: 14)
                    .accessibilityLabel("Celular com DDD")
            }

            if let error { Text(error).font(.footnote).foregroundStyle(Brand.danger) }

            Spacer()

            Button {
                Task { await send() }
            } label: {
                if isSending { ProgressView().tint(.black) } else { Text("Receber código no WhatsApp") }
            }
            .buttonStyle(.primary)
            .disabled(!PhoneFormat.isValid(digits) || isSending)
            .opacity(PhoneFormat.isValid(digits) ? 1 : 0.5)

            #if DEBUG
            if !demoOn {
                Button("Só quero ver o app (demonstração)") { AppConfig.isDemo = true; demoOn = true }
                    .font(.footnote.weight(.semibold)).frame(maxWidth: .infinity)
            } else {
                Text("Modo demonstração: (61) 98765-4321 · adm (61) 90000-0001 · código 123456")
                    .font(.caption).foregroundStyle(Brand.secondaryText).frame(maxWidth: .infinity)
            }
            #endif

            Text(LegalText.markdown("Ao continuar você concorda com os"))
                .font(.caption).foregroundStyle(Brand.secondaryText).tint(Brand.orange)
                .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                .padding(.bottom, 8)
        }
        .padding(.horizontal, 24)
        .orangeScreen()
        .onAppear { focused = true }
        .navigationDestination(item: $pending) { p in CodeView(phone: p.phone, resendIn: p.resendIn) }
    }

    private func send() async {
        isSending = true; error = nil
        defer { isSending = false }
        let phone = PhoneFormat.e164(digits)
        do {
            let r = try await session.startLogin(phone: phone)
            pending = PendingCode(phone: phone, resendIn: r.resendIn)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

enum PhoneFormat {
    static func digits(_ s: String) -> String { String(s.filter(\.isNumber).prefix(11)) }
    static func isValid(_ d: String) -> Bool { d.count == 11 && d.dropFirst(2).first == "9" }
    static func e164(_ d: String) -> String { "+55" + d }
    static func mask(_ d: String) -> String {
        var out = ""
        for (i, c) in d.enumerated() {
            if i == 0 { out += "(" }
            if i == 2 { out += ") " }
            if i == 7 { out += "-" }
            out.append(c)
        }
        return out
    }
}
