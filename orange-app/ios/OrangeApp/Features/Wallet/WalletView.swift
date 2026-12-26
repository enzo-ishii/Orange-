import SwiftUI
import PassKit

/// Carteira: cartão Orange com saldo, como funciona, Apple Wallet e extrato.
struct WalletView: View {
    @Environment(SessionStore.self) private var session
    @Environment(AppData.self) private var data
    @State private var showHowItWorks = false
    @State private var passError: String?
    @State private var showAll = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenTitle(text: "Carteira").padding(.top, 24)
                OrangeCard(balanceCents: data.wallet?.balanceCents ?? 0, cardSuffix: String(session.user?.phone.suffix(4) ?? "0000"))
                    .redacted(reason: data.wallet == nil ? .placeholder : [])

                Button { showHowItWorks = true } label: {
                    ActionRow(icon: "questionmark.circle", title: "Como funciona").card()
                }
                .buttonStyle(.plain)

                Button { Task { await addToWallet() } } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "wallet.pass.fill")
                        Text("Adicionar à Carteira da Apple").font(.system(size: 17, weight: .semibold))
                    }
                    .foregroundStyle(Brand.cream)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Brand.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(.plain)
                if let passError { Text(passError).font(.footnote).foregroundStyle(Brand.secondaryText) }

                SectionTitle(text: "Extrato").padding(.top, 6)
                statement

                Text(Copy.balanceRule).font(.caption).foregroundStyle(Brand.secondaryText)
            }
            .padding(.horizontal, 20).padding(.bottom, 20)
        }
        .refreshable { await data.refreshWallet() }
        .orangeScreen()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showHowItWorks) { HowItWorksSheet().presentationDetents([.medium, .large]) }
    }

    @ViewBuilder private var statement: some View {
        let entries = data.wallet?.entries ?? []
        if entries.isEmpty {
            Text("Seu extrato aparece aqui depois da primeira retirada.").font(.subheadline).foregroundStyle(Brand.secondaryText)
                .frame(maxWidth: .infinity).padding(24).card()
        } else {
            VStack(spacing: 0) {
                ForEach(Array((showAll ? entries : Array(entries.prefix(5))).enumerated()), id: \.element.id) { i, e in
                    if i > 0 { RowDivider() }
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(e.description).font(.system(size: 16, weight: .medium)).foregroundStyle(Brand.cream)
                            Text("\(e.kindLabel) · \(DateText.short(e.createdAt))").font(.footnote).foregroundStyle(Brand.secondaryText)
                        }
                        Spacer()
                        Text(Money.signed(e.amountCents)).font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(e.amountCents >= 0 ? Brand.positive : Brand.cream)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
            .card()
            if entries.count > 5 {
                // Link laranja centralizado, como o "Ver pedidos" do antigo.
                Button(showAll ? "Ver menos" : "Ver tudo") { withAnimation { showAll.toggle() } }
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(Brand.orange)
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
            }
        }
    }

    private func addToWallet() async {
        passError = nil
        do {
            let bytes = try await APIClient.shared.download(.walletPass)
            let pass = try PKPass(data: bytes)
            await MainActor.run {
                guard let vc = PKAddPassesViewController(pass: pass),
                      let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController
                else { return }
                root.present(vc, animated: true)
            }
        } catch {
            passError = (error as? APIError)?.message ?? "O cartão na Wallet ainda não está disponível."
        }
    }
}

/// O cartão laranja (mesmo visual do passe da Wallet).
struct OrangeCard: View {
    let balanceCents: Int
    let cardSuffix: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Orange.").font(.brand(26))
                Spacer()
                OrangeLogo(color: .black, size: 34)
            }
            Spacer()
            Text("Saldo").font(.footnote.weight(.medium)).opacity(0.75)
            Text(Money.format(balanceCents)).font(.brand(32)).contentTransition(.numericText())
            HStack {
                Text("Cartão Orange").font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "wave.3.right")
                Text("•••• \(cardSuffix)").font(.subheadline.weight(.semibold).monospacedDigit())
            }
            .padding(.top, 10)
        }
        .foregroundStyle(Color.black)
        .padding(20)
        .frame(height: 200)
        .background(
            LinearGradient(colors: [Brand.orange2, Brand.orange], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Brand.orange.opacity(0.22), radius: 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cartão Orange, saldo \(Money.format(balanceCents))")
    }
}

struct HowItWorksSheet: View {
    private let steps: [(String, String, String)] = [
        ("wave.3.right", "Encoste", "Na máquina, encoste o iPhone com o cartão Orange da Wallet."),
        ("drop.fill", "Pegue gelado", "A retirada sai da sua assinatura ou do saldo."),
        ("arrow.3.trianglepath", "Devolva a garrafa", "Cada garrafa devolvida vira saldo na sua carteira."),
        ("percent", "Ganhe cashback", "Uma parte do que você paga volta como saldo para a próxima."),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Como funciona").font(.display(28)).padding(.top, 28)
            ForEach(steps, id: \.1) { s in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: s.0).foregroundStyle(Brand.orange).frame(width: 28).font(.title3)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(s.1).font(.headline)
                        Text(s.2).font(.subheadline).foregroundStyle(Brand.secondaryText)
                    }
                }
            }
            Text(Copy.balanceRule).font(.caption).foregroundStyle(Brand.secondaryText)
            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .orangeScreen()
    }
}
