import SwiftUI

/// "Assinar": plano, como recebe, forma de pagamento e confirmação.
/// O pagamento em si roda no Mercado Pago (produto físico, fora da compra da Apple).
struct CheckoutView: View {
    @Environment(SessionStore.self) private var session
    @Environment(AppData.self) private var data
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let plan: Plan
    @State private var method: PaymentMethod = .pixAuto
    @State private var isPaying = false
    @State private var error: String?
    @State private var showWelcome = false
    @State private var welcomeNumber: Int?

    private var foundersNumber: Int? {
        guard session.user?.foundersNumber == nil, let f = data.founders, f.available > 0 else { return nil }
        return f.taken + 1
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    label("Plano")
                    HStack {
                        Text(plan.name).fontWeight(.semibold)
                        Spacer()
                        Text("\(plan.priceText) \(plan.periodText)")
                    }
                    .padding(16).card(radius: 14)

                    if let n = foundersNumber {
                        Label("Você entra na Founders Edition · Nº \(String(format: "%04d", n))", systemImage: "sparkle")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Brand.orange)
                        Text("O número final é confirmado depois do pagamento.").font(.caption).foregroundStyle(Brand.secondaryText)
                    }

                    label("Como você recebe")
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "figure.walk").foregroundStyle(Brand.orange)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(plan.bottles) garrafas \(plan.frequency == .monthly ? "por mês " : "")nos locais parceiros").font(.headline)
                            Text("Máquinas Orange, cafeterias e academias. Encoste o cartão da Wallet e retire gelado, quando quiser.")
                                .font(.subheadline).foregroundStyle(Brand.secondaryText)
                        }
                    }
                    .padding(16).card(radius: 14)

                    label("Pagamento")
                    VStack(spacing: 0) {
                        ForEach(Array(PaymentMethod.allCases.enumerated()), id: \.element) { i, m in
                            if i > 0 { RowDivider() }
                            Button { method = m } label: {
                                HStack(spacing: 14) {
                                    Image(systemName: m.icon).foregroundStyle(Brand.orange).frame(width: 24)
                                    Text(m.label)
                                    Spacer()
                                    if method == m { Image(systemName: "checkmark").foregroundStyle(Brand.orange) }
                                }
                                .padding(16).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(method == m ? .isSelected : [])
                        }
                    }
                    .card(radius: 14)

                    label("Resumo")
                    VStack(spacing: 0) {
                        InfoRow(label: "Retiradas", value: "Liberadas hoje")
                        RowDivider()
                        InfoRow(label: "Total hoje", value: plan.priceText)
                        if plan.frequency == .monthly {
                            RowDivider()
                            InfoRow(label: "Renovação", value: "Todo mês, aviso 3 dias antes")
                        }
                    }
                    .card(radius: 14)

                    Text(Copy.cancelInfo).font(.caption).foregroundStyle(Brand.secondaryText)
                    if let error { Text(error).font(.footnote).foregroundStyle(Brand.danger) }
                }
                .padding(20)
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    Task { await pay() }
                } label: {
                    if isPaying { ProgressView().tint(.black) } else { Text("Confirmar assinatura") }
                }
                .buttonStyle(.primary).disabled(isPaying)
                .padding(.horizontal, 20).padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
            .orangeScreen()
            .navigationTitle("Assinar").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.white.opacity(0.8)) }
                        .accessibilityLabel("Fechar")
                }
            }
            .fullScreenCover(isPresented: $showWelcome, onDismiss: { dismiss() }) {
                FounderWelcomeView(number: welcomeNumber)
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(white: 0.56)).padding(.top, 6)
    }

    private func pay() async {
        isPaying = true; error = nil
        defer { isPaying = false }
        do {
            let wasFounderOffer = foundersNumber
            let url = try await data.subscribe(plan: plan, method: method)
            await session.refreshUser()
            if let url {
                openURL(url) // checkout do Mercado Pago; o servidor confirma por webhook
                dismiss()
            } else if let n = session.user?.foundersNumber ?? wasFounderOffer, wasFounderOffer != nil {
                welcomeNumber = n
                showWelcome = true
            } else {
                dismiss()
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
