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
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 31) {
                    firstScreen(visibleHeight: Self.visibleHeight(geo))
                    content
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .refreshable { await data.loadAll() }
        }
        .orangeScreen(glow: true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showProfile) { NavigationStack { ProfileView() } }
        .sheet(isPresented: $showTap) { TapInfoSheet().presentationDetents([.medium]) }
        .sheet(isPresented: $showSupport) { NavigationStack { SupportView() } }
        .fullScreenCover(isPresented: $showFounders) { FoundersKitView() }
        .fullScreenCover(isPresented: $showBottles) { BottlesViewer() }
    }

    /// Altura do topo da rolagem até o topo da barra de abas, medida na tela (não depende de
    /// como os insets chegam aqui). Os nomes dos atalhos terminam 4 pt acima da barra.
    static func visibleHeight(_ geo: GeometryProxy) -> CGFloat {
        let frame = geo.frame(in: .global)
        let screenHeight = frame.maxY + geo.safeAreaInsets.bottom
        let barBottom: CGFloat = screenHeight >= 812 ? 22 : 10
        let barTop = screenHeight - barBottom - FloatingTabBar.height
        return barTop - frame.minY - 4
    }

    /// O que aparece com a tela parada: os atalhos ficam presos logo acima da barra de abas
    /// (com os nomes visíveis) em qualquer altura de tela; o vão das garrafas vai de 24 a 71 pt.
    private func firstScreen(visibleHeight: CGFloat) -> some View {
        PinActionsLayout(visibleHeight: visibleHeight) {
            VStack(alignment: .leading, spacing: 26) {
                header
                balance
                hero
            }
            actions.padding(.bottom, 6)
        }
    }

    /// Depois de rolar: retiradas, novidades, Founders e ajuda.
    private var content: some View {
        VStack(alignment: .leading, spacing: 26) {
            if let sub = data.subscription, sub.status != .cancelled { pickupsCard(sub) }
            news
            founders
            Button { showSupport = true } label: {
                ActionRow(icon: "questionmark.bubble.fill", title: "Precisa de ajuda? Fale com a gente").card()
            }
            .buttonStyle(.plain)
            if let error = data.error { ErrorBanner(message: error) { Task { await data.loadAll() } } }
        }
    }

    // MARK: Partes

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: Greeting.icon).font(.system(size: 14))
            Text("\(Greeting.text), \(session.user?.firstName ?? "")").font(.system(size: 15, weight: .medium))
            Spacer()
            Button { showProfile = true } label: { AvatarView(avatar: session.user?.avatar) }
                .accessibilityLabel("Perfil e conta")
        }
        .foregroundStyle(Brand.cream.opacity(0.8))
    }

    private var balance: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 14) {
                Text("Saldo Orange").font(.system(size: 13, weight: .medium))
                Button { hideBalance.toggle() } label: {
                    Image(systemName: hideBalance ? "eye.slash" : "eye").font(.system(size: 18))
                }
                .foregroundStyle(Brand.cream.opacity(0.8))
                .accessibilityLabel(hideBalance ? "Mostrar saldo" : "Esconder saldo")
            }
            .foregroundStyle(Brand.cream.opacity(0.8))
            Button { router.open(.carteira) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("R$").font(.brand(22))
                    Text(hideBalance ? "••••" : balanceNumber).font(.brand(40)).contentTransition(.numericText())
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Brand.cream.opacity(0.75))
                }
                .foregroundStyle(Brand.cream)
            }
            .padding(.top, 10)
            .accessibilityLabel(hideBalance ? "Saldo escondido" : "Saldo \(Money.format(data.wallet?.balanceCents ?? 0))")
            if let gain = data.wallet?.weekGainCents, gain > 0, !hideBalance {
                Text("+ \(Money.format(gain)) esta semana").font(.footnote.weight(.medium)).foregroundStyle(Brand.positive)
            }
        }
        .padding(.top, 8)
        .redacted(reason: data.wallet == nil ? .placeholder : [])
    }

    private var balanceNumber: String {
        Money.format(data.wallet?.balanceCents ?? 0).replacingOccurrences(of: "R$", with: "").trimmingCharacters(in: .whitespaces)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Copy.heroTitle).font(.display(38)).foregroundStyle(Brand.cream)
                .fixedSize(horizontal: false, vertical: true)
            Label(Copy.tagline, systemImage: "bolt.fill").font(.system(size: 15, weight: .medium)).foregroundStyle(Brand.orange)
            BottleHero()
                .frame(height: 262).frame(maxWidth: .infinity)
                .overlay(alignment: .topTrailing) {
                    Button { showBottles = true } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
                            .frame(width: 38, height: 38).background(Circle().fill(Color.white.opacity(0.06)))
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
                    Circle().stroke(Color.white.opacity(0.08), lineWidth: 5)
                    Circle().trim(from: 0, to: pickupsProgress(sub))
                        .stroke(Brand.orange, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "shippingbox.fill").font(.system(size: 18)).foregroundStyle(Brand.orange)
                }
                .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(sub.status == .paused ? "Assinatura pausada" : "\(sub.pickupsLeft) retiradas disponíveis")
                        .font(.system(size: 18, weight: .bold)).foregroundStyle(Brand.cream).lineLimit(1)
                    Text([sub.plan.name, sub.nextChargeAt.map { "renova \(DateText.weekday($0))" }].compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(Brand.secondaryText).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Brand.secondaryText)
            }
            .padding(.vertical, 12).padding(.horizontal, 16).card()
        }
        .buttonStyle(.plain)
    }

    /// Fração do anel: retiradas que ainda restam no mês.
    private func pickupsProgress(_ sub: Subscription) -> CGFloat {
        guard sub.pickupsTotal > 0 else { return 0 }
        return CGFloat(sub.pickupsLeft) / CGFloat(sub.pickupsTotal)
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
                    HStack(spacing: 16) {
                        ForEach(items) { item in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(item.tag.uppercased()).font(.system(size: 12, weight: .heavy)).tracking(1.6).foregroundStyle(Brand.orange)
                                    Spacer()
                                    Image(systemName: "bolt.fill").foregroundStyle(Brand.orange)
                                }
                                Text(item.title).font(.display(22)).foregroundStyle(Brand.cream).lineLimit(1)
                                Text(item.body).font(.subheadline).foregroundStyle(Brand.secondaryText).lineLimit(2)
                            }
                            .frame(width: 228, height: 104, alignment: .topLeading)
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

/// Dois filhos: o bloco de cima e os atalhos. O vão entre eles cresce (de `minGap` a `maxGap`)
/// para os atalhos terminarem na base da área visível, logo acima da barra de abas.
/// Num 393x852 dá ~37 pt; num 402x874, ~59 pt; com texto grande, fica em `minGap` e a tela rola.
struct PinActionsLayout: Layout {
    var visibleHeight: CGFloat
    var minGap: CGFloat = 24
    var maxGap: CGFloat = 71

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = measure(subviews, width: proposal.width)
        let width = proposal.width ?? sizes.map(\.width).max() ?? 0
        let content = sizes.reduce(CGFloat(0)) { $0 + $1.height }
        return CGSize(width: width, height: content + gap(content: content))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = measure(subviews, width: bounds.width)
        let content = sizes.reduce(CGFloat(0)) { $0 + $1.height }
        let spacing = gap(content: content)
        var y = bounds.minY
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading,
                          proposal: ProposedViewSize(width: bounds.width, height: sizes[index].height))
            y += sizes[index].height
            if index == 0 { y += spacing }
        }
    }

    private func measure(_ subviews: Subviews, width: CGFloat?) -> [CGSize] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
    }

    private func gap(content: CGFloat) -> CGFloat {
        min(maxGap, max(minGap, visibleHeight - content))
    }
}

/// Garrafa da Orange (render do modelo 3D) com brilho e leve flutuação.
struct BottleHero: View {
    @State private var float = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ZStack {
            // Brilho contido entre as garrafas: nada laranja passa para baixo delas (como no antigo).
            Ellipse().fill(Brand.orange.opacity(0.32)).frame(width: 220, height: 220).blur(radius: 50).offset(y: 35)
            Image.bundled("bottles").resizable().scaledToFit()
                .offset(y: float ? -3 : 3)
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
    static var icon: String { (hour >= 18 || hour < 5) ? "moon.stars.fill" : "sun.max.fill" }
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
