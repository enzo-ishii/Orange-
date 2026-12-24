import SwiftUI

/// Início: saudação, saldo, garrafa, atalhos, retiradas, Founders e novidades.
struct HomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(AppData.self) private var data
    @Environment(Router.self) private var router
    @AppStorage("orange.hideBalance") private var hideBalance = false
    @State private var showProfile = AppConfig.launchScreen == "perfil"
    @State private var showTap = false
    @State private var showFounders = false
    @State private var showSupport = AppConfig.launchScreen == "suporte"
    @State private var showBottles = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header
                balance
                hero
                actions
                if let sub = data.subscription, sub.status != .cancelled { pickupsCard(sub) }
                news
                founders
                Button { showSupport = true } label: {
                    ActionRow(icon: "questionmark.bubble.fill", title: "Precisa de ajuda? Fale com a gente").card()
                }
                .buttonStyle(.plain)
                if let error = data.error { ErrorBanner(message: error) { Task { await data.loadAll() } } }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .refreshable { await data.loadAll() }
        .orangeScreen()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showProfile) { NavigationStack { ProfileView() } }
        .sheet(isPresented: $showTap) { TapInfoSheet().presentationDetents([.medium]) }
        .sheet(isPresented: $showSupport) { NavigationStack { SupportView() } }
        .fullScreenCover(isPresented: $showFounders) { FoundersKitView() }
        .fullScreenCover(isPresented: $showBottles) { BottlesViewer() }
    }

    // MARK: Partes

    private var header: some View {
        HStack {
            Image(systemName: Greeting.icon).foregroundStyle(.white.opacity(0.8))
            Text("\(Greeting.text), \(session.user?.firstName ?? "")").font(.system(size: 16, weight: .medium))
            Spacer()
            Button { showProfile = true } label: { AvatarView(avatar: session.user?.avatar) }
                .accessibilityLabel("Perfil e conta")
        }
        .padding(.top, 8)
    }

    private var balance: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("Saldo Orange").font(.subheadline).foregroundStyle(.white.opacity(0.8))
                Button { hideBalance.toggle() } label: { Image(systemName: hideBalance ? "eye.slash" : "eye") }
                    .foregroundStyle(.white.opacity(0.8))
                    .accessibilityLabel(hideBalance ? "Mostrar saldo" : "Esconder saldo")
            }
            Button { router.open(.carteira) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("R$").font(.brand(18))
                    Text(hideBalance ? "••••" : balanceNumber).font(.brand(38)).contentTransition(.numericText())
                    Image(systemName: "chevron.right").font(.headline).foregroundStyle(Brand.secondaryText)
                }
                .foregroundStyle(.white)
            }
            .accessibilityLabel(hideBalance ? "Saldo escondido" : "Saldo \(Money.format(data.wallet?.balanceCents ?? 0))")
            if let gain = data.wallet?.weekGainCents, gain > 0, !hideBalance {
                Text("+ \(Money.format(gain)) esta semana").font(.footnote.weight(.medium)).foregroundStyle(Brand.positive)
            }
        }
        .redacted(reason: data.wallet == nil ? .placeholder : [])
    }

    private var balanceNumber: String {
        Money.format(data.wallet?.balanceCents ?? 0).replacingOccurrences(of: "R$", with: "").trimmingCharacters(in: .whitespaces)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Copy.heroTitle).font(.display(32)).fixedSize(horizontal: false, vertical: true)
            Label(Copy.tagline, systemImage: "bolt.fill").font(.system(size: 15, weight: .medium)).foregroundStyle(Brand.orange)
            BottleHero()
                .frame(height: 285).frame(maxWidth: .infinity)
                .overlay(alignment: .topTrailing) {
                    Button { showBottles = true } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
                            .frame(width: 38, height: 38).background(Circle().fill(Color.white.opacity(0.08)))
                    }
                    .accessibilityLabel("Ampliar garrafas")
                    .padding(.top, 20)
                }
        }
    }

    private var actions: some View {
        HStack {
            Button { showTap = true } label: { CircleAction(icon: "wave.3.right", title: "Encostar") }
            Button { router.open(.mapa) } label: { CircleAction(icon: "map.fill", title: "Máquinas") }
            ShareLink(item: URL(string: "https://bebaorange.com")!,
                      message: Text("Conheci a Orange, suco de laranja feito no dia aqui em Brasília. Baixa o app!")) {
                CircleAction(icon: "gift.fill", title: "Indicar")
            }
        }
        .buttonStyle(.plain)
    }

    private func pickupsCard(_ sub: Subscription) -> some View {
        Button { router.open(.plano) } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(Brand.orange, lineWidth: 3.5)
                    Image(systemName: "shippingbox.fill").font(.system(size: 17)).foregroundStyle(Brand.orange)
                }
                .frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(sub.status == .paused ? "Assinatura pausada" : "\(sub.pickupsLeft) retiradas disponíveis")
                        .font(.system(size: 17, weight: .bold)).lineLimit(1)
                    Text([sub.plan.name, sub.nextChargeAt.map { "renova \(DateText.weekday($0))" }].compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(Brand.secondaryText).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Brand.secondaryText)
            }
            .padding(16).card()
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var founders: some View {
        if let n = session.user?.foundersNumber {
            HStack(spacing: 12) {
                OrangeLogo(color: Brand.orange, size: 26)
                Text("Founder").font(.subheadline).foregroundStyle(Brand.secondaryText)
                Spacer()
                Text("Nº \(String(format: "%04d", n))").font(.display(22))
            }
            .padding(16).card()
        } else if let f = data.founders, f.available > 0 {
            Button { showFounders = true } label: {
                VStack(alignment: .leading, spacing: 12) {
                    Label("FOUNDERS EDITION · RESTAM \(f.available) DE \(f.total)", systemImage: "sparkles")
                        .font(.system(size: 11, weight: .bold)).tracking(1.2)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .overlay(Capsule().stroke(Color.white.opacity(0.25)))
                    Text(Copy.foundersHeadline).font(.display(30)).multilineTextAlignment(.leading)
                    Text("Ver o kit completo  ›").font(.subheadline.weight(.semibold)).foregroundStyle(Brand.orange)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18).card(radius: 22)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var news: some View {
        if let items = data.content?.news, !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Novidades")
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(items) { item in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(item.tag.uppercased()).font(.system(size: 12, weight: .heavy)).tracking(1.6).foregroundStyle(Brand.orange)
                                    Spacer()
                                    Image(systemName: "bolt.fill").foregroundStyle(Brand.orange)
                                }
                                Text(item.title).font(.display(20)).lineLimit(1)
                                Text(item.body).font(.subheadline).foregroundStyle(Brand.secondaryText).lineLimit(2)
                            }
                            .frame(width: 262, height: 104, alignment: .topLeading)
                            .padding(16).card()
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -20).contentMargins(.horizontal, 20, for: .scrollContent)
            }
        }
    }
}

/// Garrafa da Orange (render do modelo 3D) com brilho e leve flutuação.
struct BottleHero: View {
    @State private var float = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ZStack {
            Circle().fill(Brand.orange.opacity(0.32)).frame(width: 260, height: 260).blur(radius: 70)
            Image.bundled("bottles").resizable().scaledToFit()
                .shadow(color: Brand.orange.opacity(0.35), radius: 30, y: 10)
                .offset(y: float ? -6 : 6)
                .accessibilityLabel("Garrafas de suco Orange")
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { float = true }
        }
    }
}

enum Greeting {
    private static var hour: Int { Calendar.current.component(.hour, from: Date()) }
    static var text: String { hour < 5 ? "Boa noite" : hour < 12 ? "Bom dia" : hour < 18 ? "Boa tarde" : "Boa noite" }
    static var icon: String { (hour >= 18 || hour < 5) ? "moon" : "sun.max" }
}

/// "Encostar": como pagar com o cartão Orange na Wallet.
struct TapInfoSheet: View {
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "wave.3.right.circle.fill").font(.system(size: 54)).foregroundStyle(Brand.orange).padding(.top, 28)
            Text("Encoste e pegue").font(.display(28))
            Text("Abra a Wallet (ou dê dois cliques no botão lateral), escolha o cartão Orange e encoste o iPhone no leitor da máquina. O valor sai do seu saldo ou da assinatura.")
                .multilineTextAlignment(.center).foregroundStyle(Brand.secondaryText).padding(.horizontal, 24)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .orangeScreen()
    }
}

/// Garrafas em tela cheia (botão de ampliar do Início). Pinça para dar zoom.
struct BottlesViewer: View {
    @Environment(\.dismiss) private var dismiss
    @State private var zoom: CGFloat = 1
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Brand.background.ignoresSafeArea()
            Circle().fill(Brand.orange.opacity(0.3)).frame(width: 340, height: 340).blur(radius: 90)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Image.bundled("bottles").resizable().scaledToFit().padding(30)
                .scaleEffect(zoom)
                .gesture(MagnifyGesture().onChanged { zoom = min(max($0.magnification, 1), 3) }
                    .onEnded { _ in withAnimation(.spring) { zoom = 1 } })
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Garrafas de suco Orange, PET 300 ml e vidro")
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill").font(.title).foregroundStyle(.white.opacity(0.8))
            }
            .accessibilityLabel("Fechar").padding(20)
        }
        .preferredColorScheme(.dark)
    }
}
