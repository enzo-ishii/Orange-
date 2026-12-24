import SwiftUI

/// Aba Plano: escolha de plano, minha assinatura, comparação e perguntas rápidas.
struct PlanTabView: View {
    @Environment(SessionStore.self) private var session
    @Environment(AppData.self) private var data
    @State private var checkoutPlan: Plan?
    @State private var showFounders = false
    @State private var path: [String] = AppConfig.launchScreen == "assinatura" ? ["assinatura"] : []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenTitle(text: "Escolha seu plano").padding(.top, 8)
                    Text("Suco feito no dia. Você retira gelado nos locais parceiros.")
                        .foregroundStyle(Brand.secondaryText)

                    foundersCard

                    ForEach(data.plans) { plan in
                        Button { if plan.available { checkoutPlan = plan } } label: { PlanCard(plan: plan) }
                            .buttonStyle(.plain)
                            .disabled(!plan.available)
                    }

                    if let sub = data.subscription, sub.status != .cancelled {
                        SectionTitle(text: "Minhas assinaturas").padding(.top, 10)
                        NavigationLink(value: "assinatura") {
                            HStack(spacing: 14) {
                                Image(systemName: "checkmark.seal.fill").font(.title2).foregroundStyle(Brand.positive)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(sub.plan.name) · \(sub.plan.priceText) \(sub.plan.periodText)").font(.system(size: 16, weight: .semibold))
                                    Text("\(sub.pickupsLeft) de \(sub.pickupsTotal) retiradas disponíveis no mês").font(.footnote).foregroundStyle(Brand.secondaryText)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Brand.secondaryText)
                            }
                            .padding(16).card()
                        }
                        .buttonStyle(.plain)
                    }

                    if data.plans.count > 1 { ComparisonTable(plans: data.plans).padding(.top, 8) }

                    if let faq = data.content?.faq, !faq.isEmpty {
                        SectionTitle(text: "Perguntas rápidas").padding(.top, 10)
                        FAQList(items: faq)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
            .refreshable { await data.loadAll() }
            .orangeScreen()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { _ in SubscriptionView() }
            .sheet(item: $checkoutPlan) { plan in CheckoutView(plan: plan) }
            .fullScreenCover(isPresented: $showFounders) { FoundersKitView() }
        }
    }

    @ViewBuilder private var foundersCard: some View {
        if let f = data.founders, session.user?.foundersNumber == nil, f.available > 0, let plan = data.plans.first(where: \.highlight) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("FOUNDERS EDITION").font(.system(size: 12, weight: .bold)).tracking(2.5)
                    Spacer()
                    OrangeLogo(color: Brand.orange, size: 26)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("Nº").font(.display(20))
                    Text(String(format: "%04d", f.taken + 1)).font(.brand(36))
                    Text("/ \(f.total.formatted())").font(.subheadline).foregroundStyle(Brand.secondaryText)
                }
                Text("Garrafa preta exclusiva com o seu nome e o seu número, kit Founders e preço travado por 12 meses.")
                    .font(.footnote).foregroundStyle(Brand.secondaryText)
                ProgressView(value: Double(f.taken), total: Double(f.total)).tint(Brand.orange)
                Text("Restam \(f.available)").font(.caption).foregroundStyle(Brand.secondaryText)
                Button("Garantir meu número") { checkoutPlan = plan }.buttonStyle(.outline)
                Button("Ver o kit completo") { showFounders = true }.font(.footnote.weight(.semibold)).frame(maxWidth: .infinity)
            }
            .padding(18)
            .card(radius: 22)
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Brand.orange.opacity(0.5)))
        }
    }
}

struct PlanCard: View {
    let plan: Plan
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if plan.highlight {
                Text("MAIS PEDIDO").font(.system(size: 11, weight: .heavy)).tracking(1)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Brand.orange, in: Capsule()).foregroundStyle(.black)
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(plan.name).font(.display(24))
                    Text(plan.subtitle).font(.subheadline).foregroundStyle(Brand.secondaryText)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(plan.priceText).font(.system(size: 17, weight: .bold))
                    Text(plan.periodText).font(.caption).foregroundStyle(Brand.secondaryText)
                    if plan.available { Image(systemName: "chevron.right").foregroundStyle(Brand.secondaryText).padding(.top, 4) }
                }
            }
            if plan.highlight, let per = plan.perBottleText {
                Text("\(plan.bottles) × 300 ml · \(per) por garrafa").font(.footnote.weight(.semibold)).foregroundStyle(Brand.orange)
            }
        }
        .padding(18)
        .card(radius: 20)
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(plan.highlight ? Brand.orange : .clear, lineWidth: 1.5))
        .opacity(plan.available ? 1 : 0.75)
        .accessibilityElement(children: .combine)
    }
}

struct ComparisonTable: View {
    let plans: [Plan]
    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
            GridRow {
                Text("")
                ForEach(plans) { Text($0.name).fontWeight(.semibold) }
            }
            row("Garrafas") { "\($0.bottles)" }
            row("Frequência") { $0.frequencyText }
            row("Por garrafa") { $0.perBottleText ?? "Em breve" }
            row("Cashback") { "\($0.cashbackPercent)%" }
            row("Retirada") { _ in "Grátis" }
        }
        .font(.system(size: 13))
        .padding(16).card()
    }

    private func row(_ label: String, _ value: @escaping (Plan) -> String) -> some View {
        GridRow {
            Text(label).foregroundStyle(Brand.secondaryText)
            ForEach(plans) { Text(value($0)) }
        }
    }
}

struct FAQList: View {
    let items: [FAQItem]
    @State private var open: FAQItem?
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                if i > 0 { RowDivider() }
                Button { withAnimation(.snappy) { open = open == item ? nil : item } } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(item.q).font(.system(size: 15, weight: .medium)).multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "chevron.right").rotationEffect(.degrees(open == item ? 90 : 0))
                                .foregroundStyle(Brand.secondaryText)
                        }
                        if open == item { Text(item.a).font(.subheadline).foregroundStyle(Brand.secondaryText) }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }
}
