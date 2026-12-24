import Foundation

/// Todos os textos de marketing do app ficam aqui, para trocar num lugar só.
///
/// ATENÇÃO (parecer jurídico em /legal): "100% natural", "proteico" e "sem açúcar"
/// são alegações que a ANVISA (RDC 429/2020, IN 75/2020) pode questionar. O colágeno quase não
/// conta como proteína na rotulagem. Até o Enzo decidir, as versões seguras ficam ativas e as
/// originais dos prints ficam guardadas em `Original` para voltar com uma linha.
enum Copy {
    /// Troque para `true` só depois de validar as alegações com a ANVISA/advogado.
    static let useOriginalClaims = false

    enum Original {
        static let tagline = "Suco de laranja proteico, 100% natural"
        static let onboardingProduct = "Suco de laranja 100% natural, com colágeno e espremido no dia. Mais energia, sem açúcar adicionado."
        static let onboardingProductTitle = "Proteico"
    }

    enum Safe {
        static let tagline = "Suco de laranja com colágeno, feito no dia"
        static let onboardingProduct = "Suco de laranja com colágeno, espremido no dia. Gelado e pronto para a sua rotina."
        static let onboardingProductTitle = "Com colágeno"
    }

    static var tagline: String { useOriginalClaims ? Original.tagline : Safe.tagline }
    static var onboardingProductTitle: String { useOriginalClaims ? Original.onboardingProductTitle : Safe.onboardingProductTitle }
    static var onboardingProduct: String { useOriginalClaims ? Original.onboardingProduct : Safe.onboardingProduct }

    static let heroTitle = "O lado mais vivo\nda sua rotina."
    static let foundersHeadline = "Mil números.\nUm deles é seu."

    static let onboarding: [(title: String, body: String, symbol: String)] = [
        (onboardingProductTitle, onboardingProduct, "drop.fill"),
        ("Praticidade", "Retire gelado nos locais parceiros, perto de onde você já passa: máquinas, cafeterias e academias.", "mappin.and.ellipse"),
        ("Conveniência", "Seu cartão Orange fica na Wallet. Encoste o iPhone, pegue a garrafa e ganhe cashback.", "wave.3.right"),
    ]

    static let subscriptionRules = "Pausar vai de 1 a 3 meses, sem cobrança, e volta sozinha. Retiradas não usadas no mês não acumulam."
    static let balanceRule = "O saldo vale só na Orange. Não vira dinheiro nem pode ser transferido."
    static let cancelInfo = "Você pode cancelar quando quiser, aqui mesmo, sem multa. Compras feitas há menos de 7 dias podem ser devolvidas por inteiro (CDC art. 49)."
}
