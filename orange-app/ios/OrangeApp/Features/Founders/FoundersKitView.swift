import SwiftUI

/// O kit Founders em 7 páginas ("Mil números. Um deles é seu.").
/// Os textos ficam em `FoundersKit.pages` para trocar fácil; fotos opcionais "founders-1...7" no Assets.
struct FoundersKitView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppData.self) private var data
    @State private var page = 0
    @State private var checkoutPlan: Plan?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if let f = data.founders {
                    Label("FOUNDERS EDITION · RESTAM \(f.available) DE \(f.total)", systemImage: "sparkles")
                        .font(.system(size: 11, weight: .bold)).tracking(1.2)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .overlay(Capsule().stroke(Color.white.opacity(0.25)))
                }
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.white.opacity(0.7)) }
                    .accessibilityLabel("Fechar")
            }
            .padding(.horizontal, 20).padding(.top, 10)

            Text(Copy.foundersHeadline).font(.display(34)).padding(.horizontal, 20).padding(.top, 18)

            TabView(selection: $page) {
                ForEach(FoundersKit.pages.indices, id: \.self) { i in
                    FoundersPageImage(index: i).tag(i).padding(.horizontal, 20)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 300)

            HStack {
                PageDots(count: FoundersKit.pages.count, index: page)
                Spacer()
                Text("\(page + 1)/\(FoundersKit.pages.count)").font(.footnote).foregroundStyle(Brand.secondaryText)
            }
            .padding(.horizontal, 20).padding(.top, 14)

            VStack(alignment: .leading, spacing: 6) {
                Text(FoundersKit.pages[page].title).font(.system(size: 20, weight: .semibold))
                Text(FoundersKit.pages[page].subtitle).foregroundStyle(Brand.secondaryText)
                Text(FoundersKit.footer).font(.subheadline).foregroundStyle(Brand.secondaryText).padding(.top, 12)
            }
            .padding(.horizontal, 20).padding(.top, 16)
            .animation(.easeInOut, value: page)

            Spacer()

            if let plan = data.plans.first(where: \.highlight), let f = data.founders {
                Button("Garantir o Nº \(String(format: "%04d", f.taken + 1)) · \(plan.priceText)\(plan.frequency == .monthly ? "/mês" : "")") {
                    checkoutPlan = plan
                }
                .buttonStyle(.primary).padding(.horizontal, 20)
                Text("\(plan.bottles) garrafas \(plan.periodText) · cancele quando quiser")
                    .font(.caption).foregroundStyle(Brand.secondaryText).frame(maxWidth: .infinity).padding(.vertical, 10)
            }
        }
        .orangeScreen()
        .sheet(item: $checkoutPlan) { CheckoutView(plan: $0) }
    }
}

enum FoundersKit {
    static let pages: [(title: String, subtitle: String, symbol: String)] = [
        ("A caixa", "Preta, magnética, com o seu número na tampa.", "shippingbox.fill"),
        ("A garrafa preta", "Exclusiva, com o seu nome e o seu número.", "waterbottle.fill"),
        ("O copo", "Gravado a laser com o seu número no fundo.", "cup.and.saucer.fill"),
        ("Uma carta do fundador", "Assinada, para os mil primeiros.", "envelope.fill"),
        ("O cartão Orange", "Na Wallet, com o seu número de Founder.", "creditcard.fill"),
        ("Preço travado", "O preço do seu plano fica congelado por 12 meses.", "lock.fill"),
        ("Antes de todo mundo", "Sabores e novidades chegam primeiro para você.", "star.fill"),
    ]
    static let footer = "Preço congelado. Novidades antes de todo mundo."
}

struct FoundersPageImage: View {
    let index: Int
    var body: some View {
        if UIImage(named: "founders-\(index + 1)") != nil {
            Image.bundled("founders-\(index + 1)").resizable().scaledToFill()
                .frame(maxWidth: .infinity).frame(height: 280).clipShape(RoundedRectangle(cornerRadius: 22))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 22).fill(
                    LinearGradient(colors: [Color(white: 0.16), Color(white: 0.06)], startPoint: .top, endPoint: .bottom))
                Image(systemName: FoundersKit.pages[index].symbol)
                    .font(.system(size: 90, weight: .light)).foregroundStyle(Brand.orange.opacity(0.9))
                    .shadow(color: Brand.orange.opacity(0.4), radius: 30)
            }
            .frame(height: 280)
            .accessibilityHidden(true)
        }
    }
}

/// "Ficamos felizes, Enzo, que você quer apoiar a Orange." depois da assinatura Founders.
struct FounderWelcomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    let number: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Spacer()
            OrangeLogo(color: Brand.cream, size: 56)
            Group {
                Text("Ficamos felizes,").foregroundStyle(.white)
                Text("\(session.user?.firstName ?? "você"),").foregroundStyle(Brand.orange)
            }
            .font(.display(38))
            Text("que você quer apoiar\na Orange.").font(.display(28)).foregroundStyle(.white.opacity(0.85))
            if let number {
                Text("Você vai ser o Founder").font(.subheadline.weight(.semibold)).foregroundStyle(Brand.orange).padding(.top, 24)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("Nº").font(.brand(24))
                    Text(String(format: "%04d", number)).font(.brand(64))
                }
                .foregroundStyle(Brand.orange)
                Text("Um dos mil primeiros. Esse número é seu para sempre, gravado no fundo do seu copo.")
                    .foregroundStyle(Brand.secondaryText)
            }
            Spacer()
            Button("Continuar") { dismiss() }.buttonStyle(.primary)
        }
        .padding(24)
        .orangeScreen()
    }
}
