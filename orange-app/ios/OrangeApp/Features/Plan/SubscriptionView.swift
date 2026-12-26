import SwiftUI

/// Minha assinatura. Cancelar fica a dois toques, sem tela de retenção (Decreto 7.962/2013).
struct SubscriptionView: View {
    @Environment(AppData.self) private var data
    @State private var confirmCancel = false
    @State private var showPause = false
    @State private var showChange = false
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenTitle(text: "Minha assinatura")
                if let sub = data.subscription {
                    statusCard(sub)
                    VStack(spacing: 0) {
                        InfoRow(label: "Retiradas no mês", value: "\(sub.pickupsLeft) de \(sub.pickupsTotal) disponíveis")
                        RowDivider()
                        InfoRow(label: "Onde retirar", value: "Locais parceiros (Mapa)")
                        RowDivider()
                        InfoRow(label: "Próxima cobrança", value: sub.nextChargeAt.map(DateText.weekday) ?? "—")
                        RowDivider()
                        InfoRow(label: "Pagamento", value: sub.paymentMethod.label)
                    }
                    .card()

                    if sub.status != .cancelled {
                        VStack(spacing: 0) {
                            if sub.status == .paused {
                                Button { run(.resume) } label: { ActionRow(icon: "play.fill", title: "Retomar assinatura") }
                            } else {
                                Button { showPause = true } label: { ActionRow(icon: "pause.fill", title: "Pausar assinatura") }
                            }
                            RowDivider()
                            Button { showChange = true } label: { ActionRow(icon: "arrow.triangle.2.circlepath", title: "Trocar de plano") }
                        }
                        .buttonStyle(.plain).card()

                        Text(Copy.subscriptionRules).font(.footnote).foregroundStyle(Brand.secondaryText)

                        Button { confirmCancel = true } label: {
                            Text("Cancelar assinatura").foregroundStyle(Brand.danger)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                        }
                        .buttonStyle(.plain).card()
                    }
                } else {
                    Text("Você ainda não tem assinatura.").foregroundStyle(Brand.secondaryText)
                }
                if busy { ProgressView().frame(maxWidth: .infinity) }
                if let error { Text(error).font(.footnote).foregroundStyle(Brand.danger) }
            }
            .padding(.horizontal, 20).padding(.bottom, 20)
        }
        .orangeScreen()
        .confirmationDialog("Cancelar a assinatura?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancelar assinatura", role: .destructive) { run(.cancel) }
            Button("Voltar", role: .cancel) {}
        } message: {
            Text("As retiradas que já foram pagas continuam valendo até o fim do mês. Você recebe a confirmação por e-mail/WhatsApp.")
        }
        .confirmationDialog("Pausar por quanto tempo?", isPresented: $showPause, titleVisibility: .visible) {
            ForEach(1...3, id: \.self) { m in Button(m == 1 ? "1 mês" : "\(m) meses") { run(.pause(months: m)) } }
        }
        .confirmationDialog("Trocar para qual plano?", isPresented: $showChange, titleVisibility: .visible) {
            ForEach(data.plans.filter { $0.available && $0.id != data.subscription?.plan.id }) { p in
                Button("\(p.name) · \(p.priceText)") { run(.change(planId: p.id)) }
            }
        } message: {
            Text(data.plans.filter(\.available).count > 1 ? "A troca vale a partir da próxima cobrança." : "Novos planos chegam em breve.")
        }
    }

    private func statusCard(_ sub: Subscription) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(sub.statusLabel, systemImage: sub.status == .active ? "checkmark.circle.fill" : "pause.circle.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(sub.status == .active ? Brand.positive : Brand.orange)
            Text("\(sub.plan.name) · \(sub.plan.bottles) × 300 ml").font(.display(24))
            Text("\(sub.plan.priceText) \(sub.plan.periodText)").font(.subheadline).foregroundStyle(Brand.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16).card()
        // Contorno laranja fino e escuro, como no antigo.
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(hex: 0x5A2A08), lineWidth: 1))
    }

    private func run(_ action: Endpoint.SubscriptionAction) {
        Task {
            busy = true; error = nil
            defer { busy = false }
            do { try await data.perform(action) } catch { self.error = error.localizedDescription }
        }
    }
}
