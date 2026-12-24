import SwiftUI

/// Apresentação em 3 páginas (Produto, Praticidade, Conveniência).
/// Para usar as ilustrações originais, adicione imagens "onboarding-1/2/3" no Assets.
struct OnboardingView: View {
    @Environment(SessionStore.self) private var session
    @State private var page = 0
    private let pages = Copy.onboarding

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Pular") { finish() }
                    .font(.subheadline).foregroundStyle(Brand.secondaryText)
                    .opacity(page < pages.count - 1 ? 1 : 0)
            }
            .padding(.horizontal, 24).frame(height: 36)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    VStack(spacing: 18) {
                        OnboardingIllustration(index: i, symbol: pages[i].symbol)
                        Text(pages[i].title).font(.display(32)).padding(.top, 12)
                        Text(pages[i].body)
                            .font(.system(size: 16)).foregroundStyle(Brand.secondaryText)
                            .multilineTextAlignment(.center).padding(.horizontal, 28)
                        Spacer()
                    }
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            PageDots(count: pages.count, index: page).padding(.bottom, 22)

            Button(page < pages.count - 1 ? "Próximo" : "Começar") {
                if page < pages.count - 1 { withAnimation { page += 1 } } else { finish() }
            }
            .buttonStyle(.primary).padding(.horizontal, 24)

            HStack(spacing: 4) {
                Text("Já tem conta?").foregroundStyle(Brand.secondaryText)
                Button("Entrar") { finish() }.fontWeight(.semibold)
            }
            .font(.subheadline).padding(.vertical, 18)
        }
        .orangeScreen()
    }

    private func finish() { session.hasSeenOnboarding = true }
}

/// Ilustração: imagem do Assets se existir; senão, uma cidade laranja desenhada em código.
struct OnboardingIllustration: View {
    let index: Int
    let symbol: String

    var body: some View {
        if UIImage(named: "onboarding-\(index + 1)") != nil {
            Image.bundled("onboarding-\(index + 1)").resizable().scaledToFill().frame(height: 380).clipped()
        } else {
            ZStack {
                Skyline().fill(Brand.orange.opacity(0.9)).frame(height: 300).offset(y: -30)
                Skyline(seed: 7).fill(Color.white.opacity(0.12)).frame(height: 240).offset(y: 10)
                Rectangle().fill(Brand.background).frame(height: 90).offset(y: 150)
                Circle().fill(Brand.cream).frame(width: 170, height: 170)
                    .overlay(Image(systemName: symbol).font(.system(size: 64, weight: .bold)).foregroundStyle(Brand.orange))
                    .shadow(color: Brand.orange.opacity(0.5), radius: 30)
                    .offset(y: 40)
            }
            .frame(height: 380).frame(maxWidth: .infinity).clipped()
            .accessibilityHidden(true)
        }
    }
}

/// Silhueta de prédios gerada de forma determinística.
struct Skyline: Shape {
    var seed: UInt64 = 3
    func path(in rect: CGRect) -> Path {
        var p = Path()
        var x: CGFloat = 0
        var s = seed
        func next() -> CGFloat { s = s &* 6364136223846793005 &+ 1442695040888963407; return CGFloat((s >> 33) % 1000) / 1000 }
        p.move(to: CGPoint(x: 0, y: rect.maxY))
        while x < rect.maxX {
            let w = 24 + next() * 40
            let h = rect.height * (0.35 + next() * 0.65)
            p.addLine(to: CGPoint(x: x, y: rect.maxY - h))
            p.addLine(to: CGPoint(x: x + w, y: rect.maxY - h))
            p.addLine(to: CGPoint(x: x + w, y: rect.maxY))
            x += w + 4
            p.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        p.closeSubpath()
        return p
    }
}
