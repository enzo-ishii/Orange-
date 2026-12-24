import SwiftUI

/// Geometria da logo animada (mesma da logo do site, logo-motion/orange-logo-intro.html).
/// As peças (anel, brilho, folha) ficam em Resources/Images como PNG brancos do quadro inteiro,
/// para a animação só mexer em camadas prontas (barato até em aparelho fraco).
enum LogoPaths {
    /// Quadro do SVG original; as imagens logo-*.png cobrem exatamente este retângulo.
    static let viewBox = CGRect(x: -120, y: -140, width: 1026, height: 1259)
    static let center = CGPoint(x: 403, y: 588)
    static let leafPivot = CGPoint(x: 432, y: 190)
    static let base = CGPoint(x: 403, y: 980)

    /// Ponto do SVG como UnitPoint do quadro (âncora para girar e escalar).
    static func unit(_ p: CGPoint) -> UnitPoint {
        UnitPoint(x: (p.x - viewBox.minX) / viewBox.width, y: (p.y - viewBox.minY) / viewBox.height)
    }

    /// Trilha circular por onde o anel "abre" (começa no talo e gira no sentido horário).
    static let ringTrack: Path = {
        var p = Path()
        p.addArc(center: CGPoint(x: 403, y: 587.7), radius: 352, startAngle: .degrees(-80), endAngle: .degrees(280), clockwise: false)
        return p
    }()

    /// Trilha curta por onde o brilho risca.
    static let shineTrack: Path = {
        var p = Path()
        p.addArc(center: CGPoint(x: 398.3, y: 573.6), radius: 262, startAngle: .degrees(-161.4), endAngle: .degrees(-114.4), clockwise: false)
        return p
    }()
}

/// Desenha uma trilha do SVG dentro do retângulo da view (para usar com .trim e .stroke).
struct LogoTrack: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path {
        let box = LogoPaths.viewBox
        let k = rect.width / box.width
        return path.applying(CGAffineTransform(translationX: -box.minX, y: -box.minY)
            .concatenating(CGAffineTransform(scaleX: k, y: k))
            .concatenating(CGAffineTransform(translationX: rect.minX, y: rect.minY)))
    }
}
