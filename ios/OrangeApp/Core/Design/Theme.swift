import SwiftUI

/// Cores e fontes da marca Orange (manual da marca).
enum Brand {
    static let orange = Color(hex: 0xFF6A00)
    static let orange2 = Color(hex: 0xFF8A1F)
    static let cream = Color(hex: 0xFFF4E6)
    static let ink = Color(hex: 0x111111)
    static let green = Color(hex: 0x183A2A)
    /// Verde-menta do app antigo ("+ R$ 3,25 esta semana").
    static let positive = Color(hex: 0x80EAAD)
    static let danger = Color(hex: 0xFF5A4E)

    /// Fundo preto puro, como no app antigo.
    static let background = Color.black
    /// Cartões cinza neutro opaco (#141414), quase sem contorno.
    static let card = Color(hex: 0x141414)
    static let cardStroke = Color.white.opacity(0.04)
    /// Texto principal (creme) e secundário (creme a 78%).
    static let text = cream
    static let secondaryText = cream.opacity(0.78)

    /// Brilho do Início: degradê vertical marrom-escuro que termina em preto (igual da esquerda à direita).
    static var glow: some View {
        LinearGradient(stops: [
            .init(color: Color(hex: 0x1A0E04), location: 0),
            .init(color: Color(hex: 0x150A03), location: 0.23),
            .init(color: Color(hex: 0x0F0802), location: 0.47),
            .init(color: Color(hex: 0x030100), location: 0.70),
            .init(color: .black, location: 0.82)
        ], startPoint: .top, endPoint: .bottom)
        .ignoresSafeArea()
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

extension Font {
    /// Títulos editoriais (Fraunces Black).
    static func display(_ size: CGFloat) -> Font { .custom("Fraunces-Black", size: size, relativeTo: .largeTitle) }
    /// Números e selos (Archivo Black).
    static func brand(_ size: CGFloat) -> Font { .custom("ArchivoBlack-Regular", size: size, relativeTo: .title) }
    /// Detalhes técnicos, números de pedido e etiquetas (DM Mono).
    static func mono(_ size: CGFloat, medium: Bool = false) -> Font {
        .custom(medium ? "DMMono-Medium" : "DMMono-Regular", size: size, relativeTo: .body)
    }
}

enum Money {
    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = Locale(identifier: "pt_BR")
        return f
    }()

    static func format(_ cents: Int) -> String {
        formatter.string(from: NSNumber(value: Double(cents) / 100)) ?? "R$ 0,00"
    }

    /// "+ R$ 1,00" / "– R$ 8,00"
    static func signed(_ cents: Int) -> String {
        (cents >= 0 ? "+ " : "– ") + format(abs(cents))
    }
}

enum DateText {
    private static let ptBR = Locale(identifier: "pt_BR")

    /// "23 de nov" (abreviado e sem o ponto que o pt_BR coloca).
    static func short(_ date: Date) -> String {
        clean(date.formatted(.dateTime.day().month(.abbreviated).locale(ptBR)))
    }
    /// "sáb, 12 de dez"
    static func weekday(_ date: Date) -> String {
        clean(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(ptBR)))
    }
    private static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: ".", with: "")
    }
}

extension Image {
    /// Imagem PNG solta no pacote do app (Resources/Images). Funciona igual no Xcode e no xtool,
    /// que não compila Asset Catalogs.
    static func bundled(_ name: String) -> Image {
        Image(uiImage: UIImage(named: name) ?? UIImage())
    }
}
