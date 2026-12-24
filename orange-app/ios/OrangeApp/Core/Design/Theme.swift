import SwiftUI

/// Cores e fontes da marca Orange (manual da marca).
enum Brand {
    static let orange = Color(hex: 0xFF6A00)
    static let orange2 = Color(hex: 0xFF8A1F)
    static let cream = Color(hex: 0xFFF4E6)
    static let ink = Color(hex: 0x111111)
    static let green = Color(hex: 0x183A2A)
    static let positive = Color(hex: 0x3DDC84)
    static let danger = Color(hex: 0xFF5A4E)

    static let background = Color(hex: 0x0B0908)
    static let card = Color.white.opacity(0.07)
    static let cardStroke = Color.white.opacity(0.08)
    static let secondaryText = Color.white.opacity(0.6)

    /// Brilho alaranjado do topo das telas (como no app antigo).
    static var glow: some View {
        RadialGradient(colors: [orange.opacity(0.28), .clear], center: .topLeading, startRadius: 10, endRadius: 520)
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
    static func short(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "pt_BR")))
    }
    static func weekday(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "pt_BR")))
    }
}

extension Image {
    /// Imagem PNG solta no pacote do app (Resources/Images). Funciona igual no Xcode e no xtool,
    /// que não compila Asset Catalogs.
    static func bundled(_ name: String) -> Image {
        Image(uiImage: UIImage(named: name) ?? UIImage())
    }
}
