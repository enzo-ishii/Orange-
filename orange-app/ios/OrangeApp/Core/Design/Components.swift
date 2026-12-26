import SwiftUI

// Peças de interface reaproveitadas em todas as telas. Mude aqui para mudar o app inteiro.

struct PrimaryButtonStyle: ButtonStyle {
    var filled = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(filled ? Color.black : Brand.orange)
            .background(filled ? Brand.orange : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Brand.orange, lineWidth: filled ? 0 : 1.5))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
    static var outline: PrimaryButtonStyle { PrimaryButtonStyle(filled: false) }
}

/// Fundo padrão dos cartões (#141414 opaco, contorno quase invisível), como no app antigo.
struct CardBackground: ViewModifier {
    var radius: CGFloat = 22
    func body(content: Content) -> some View {
        content
            .background(Brand.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Brand.cardStroke))
    }
}

extension View {
    func card(radius: CGFloat = 22) -> some View { modifier(CardBackground(radius: radius)) }

    /// Fundo preto das telas. `glow: true` (só no Início) põe o degradê marrom do topo.
    func orangeScreen(glow: Bool = false) -> some View {
        background {
            ZStack {
                Brand.background.ignoresSafeArea()
                if glow { Brand.glow }
            }
        }
        .preferredColorScheme(.dark)
    }
}

/// Título grande em Fraunces ("Carteira", "Minha assinatura").
struct ScreenTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.display(34)).foregroundStyle(Brand.cream)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 20, weight: .semibold)).foregroundStyle(Brand.cream)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Linha "rótulo ........ valor" dentro de um cartão.
struct InfoRow: View {
    let label: String
    let value: String
    var body: some View {
        HStack {
            Text(label).foregroundStyle(Brand.secondaryText)
            Spacer(minLength: 12)
            Text(value).fontWeight(.medium).multilineTextAlignment(.trailing)
        }
        .font(.system(size: 15))
        .padding(.horizontal, 16).padding(.vertical, 13)
    }
}

/// Linha com ícone laranja, título e seta ("Pausar assinatura  >").
struct ActionRow: View {
    let icon: String
    let title: String
    var tint: Color = Brand.orange
    var showsChevron = true
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon).foregroundStyle(tint).frame(width: 24)
            Text(title).foregroundStyle(Brand.cream)
            Spacer()
            if showsChevron { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Brand.secondaryText) }
        }
        .font(.system(size: 16))
        .padding(.horizontal, 16).padding(.vertical, 15)
        .contentShape(Rectangle())
    }
}

/// Divisor fino usado entre linhas de um cartão.
struct RowDivider: View {
    var body: some View { Divider().overlay(Color.white.opacity(0.06)).padding(.leading, 16) }
}

/// Botão redondo da Home ("Encostar", "Máquinas", "Indicar").
struct CircleAction: View {
    let icon: String
    let title: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Brand.orange)
                .frame(width: 55, height: 55)
                .background(Circle().fill(Color.white.opacity(0.12)))
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Brand.cream)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Logo (PNG da marca em modo template, pinta com qualquer cor).
struct OrangeLogo: View {
    var color: Color = Brand.cream
    var size: CGFloat = 44
    var body: some View {
        Image.bundled("logo").resizable().renderingMode(.template).scaledToFit()
            .foregroundStyle(color).frame(width: size, height: size)
            .accessibilityLabel("Orange")
    }
}

/// Avatar do usuário: Gomo, laranja ou foto.
struct AvatarView: View {
    let avatar: String?
    var size: CGFloat = 40
    var body: some View {
        ZStack {
            Circle().fill(Color(hex: 0x2A160A))
            if let avatar, let url = URL(string: avatar), url.scheme?.hasPrefix("http") == true {
                AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { ProgressView() }
                    .clipShape(Circle())
            } else if avatar == "laranja" {
                Circle().fill(Brand.orange).frame(width: size * 0.42, height: size * 0.42).offset(y: size * 0.05)
                OrangeLogo(color: Brand.orange2, size: size * 0.6)
            } else {
                // Gomo, o mascote (padrão)
                Image.bundled("gomo-avatar").resizable().scaledToFit().padding(size * 0.2)
            }
        }
        .frame(width: size, height: size)
        .overlay(Circle().stroke(Brand.orange.opacity(0.18), lineWidth: 1))
    }
}

/// Pontinhos de página (o atual vira um traço laranja).
struct PageDots: View {
    let count: Int
    let index: Int
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(i == index ? Brand.orange : Color.white.opacity(0.25))
                    .frame(width: i == index ? 22 : 6, height: 6)
            }
        }
        .animation(.spring(duration: 0.3), value: index)
        .accessibilityHidden(true)
    }
}

/// Faixa de erro com tentar de novo.
struct ErrorBanner: View {
    let message: String
    var retry: (() -> Void)?
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Brand.orange)
            Text(message).font(.footnote)
            Spacer()
            if let retry { Button("Tentar de novo", action: retry).font(.footnote.weight(.semibold)).tint(Brand.orange) }
        }
        .padding(14).card(radius: 14)
    }
}
