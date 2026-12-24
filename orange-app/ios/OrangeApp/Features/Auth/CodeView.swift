import SwiftUI

/// Passo 2: código de 6 dígitos que chegou no WhatsApp.
struct CodeView: View {
    @Environment(SessionStore.self) private var session
    let phone: String
    @State var resendIn: Int
    @State private var code = ""
    @State private var error: String?
    @State private var isVerifying = false
    @FocusState private var focused: Bool
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "message.fill").font(.system(size: 30)).foregroundStyle(Brand.orange).padding(.top, 30)
            Text("Digite o código").font(.display(34))
            Text("Enviamos para o WhatsApp de \(PhoneFormat.mask(String(phone.dropFirst(3)))).")
                .foregroundStyle(Brand.secondaryText)

            ZStack {
                TextField("", text: $code)
                    .keyboardType(.numberPad).textContentType(.oneTimeCode)
                    .focused($focused).opacity(0.02)
                    .onChange(of: code) { _, new in
                        code = String(new.filter(\.isNumber).prefix(6))
                        if code.count == 6 { Task { await verify() } }
                    }
                    .accessibilityLabel("Código de 6 dígitos")
                HStack(spacing: 10) {
                    ForEach(0..<6, id: \.self) { i in
                        let chars = Array(code)
                        Text(i < chars.count ? String(chars[i]) : "")
                            .font(.brand(26))
                            .frame(maxWidth: .infinity, minHeight: 60)
                            .card(radius: 12)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(i == chars.count ? Brand.orange : .clear, lineWidth: 1.5))
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .onTapGesture { focused = true }

            if let error { Text(error).font(.footnote).foregroundStyle(Brand.danger) }
            if isVerifying { ProgressView().frame(maxWidth: .infinity) }

            HStack {
                if resendIn > 0 {
                    Text("Reenviar em \(resendIn)s").foregroundStyle(Brand.secondaryText)
                } else {
                    Button("Reenviar no WhatsApp") { Task { await resend(channel: "whatsapp") } }
                    Spacer()
                    Button("Receber por SMS") { Task { await resend(channel: "sms") } }
                        .foregroundStyle(Brand.secondaryText)
                }
            }
            .font(.subheadline.weight(.medium))

            Spacer()
            if AppConfig.isDemo {
                Text("Modo demonstração: use 123456").font(.caption).foregroundStyle(Brand.secondaryText).frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 24)
        .orangeScreen()
        .onAppear { focused = true }
        .onReceive(timer) { _ in if resendIn > 0 { resendIn -= 1 } }
    }

    private func verify() async {
        guard !isVerifying else { return }
        isVerifying = true; error = nil
        defer { isVerifying = false }
        do {
            try await session.verify(phone: phone, code: code)
        } catch let e as APIError {
            error = e.message
            code = ""
        } catch {
            self.error = APIError.unknown.message
        }
    }

    private func resend(channel: String) async {
        do {
            let r: PhoneStartResponse = try await APIClient.shared.send(.phoneStart(phone, channel: channel))
            resendIn = r.resendIn
        } catch { self.error = error.localizedDescription }
    }
}
