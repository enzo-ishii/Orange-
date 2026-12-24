import SwiftUI

/// Abertura: só a logo, sem texto. Uma gota de suco cai, o anel abre girando,
/// o brilho risca, a folha brota e a laranja dá uma mexidinha com mola.
/// Mesma coreografia da logo animada do site (logo-motion/orange-logo-intro.html).
struct SplashView: View {
    var onFinished: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    static let duration: Double = 2.9

    var body: some View {
        ZStack {
            Brand.ink.ignoresSafeArea()
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let t = reduceMotion ? Self.duration : min(timeline.date.timeIntervalSince(start), Self.duration)
                LogoIntroCanvas(t: t)
                    .frame(width: 170, height: 209)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Orange")
        .task {
            start = Date()
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.4 : Self.duration + 0.35))
            onFinished()
        }
    }
}

/// Desenha um quadro da animação no instante `t` (função pura do tempo).
struct LogoIntroCanvas: View {
    let t: Double
    var ink: Color = Brand.cream
    var juice: Color = Brand.orange

    var body: some View {
        Canvas { ctx, size in
            let box = LogoPaths.viewBox
            let k = min(size.width / box.width, size.height / box.height)
            ctx.translateBy(x: (size.width - box.width * k) / 2, y: (size.height - box.height * k) / 2)
            ctx.scaleBy(x: k, y: k)
            ctx.translateBy(x: -box.minX, y: -box.minY)

            let C = LogoPaths.center, F = LogoPaths.leafPivot

            // 1) gota de suco cai e incha no centro
            let pq = E.phase(t, 0, 0.42), ps = E.phase(t, 0.42, 0.7)
            let r = t < 0.42 ? 70 * E.outBack(pq, 2.2) : 70 * (1 - E.inOut(ps))
            if r > 0 {
                let cy = C.y - 260 * (1 - E.outCubic(pq))
                ctx.fill(Path(ellipseIn: CGRect(x: C.x - r, y: cy - r, width: 2 * r, height: 2 * r)), with: .color(juice))
            }

            // 5) mexidinha final (vale para a logo inteira)
            let pm = t - 1.95
            let sq = pm > 0 ? E.spring(pm, 15, 3.6) * 0.07 : 0
            let rz = pm > 0 ? E.spring(pm, 10, 3.2) * 3.5 : 0
            let fw = pm > 0 ? E.spring(pm + 0.12, 13, 2.6) * 14 : 0
            var logo = ctx
            logo.rotate(around: CGPoint(x: C.x, y: 980), degrees: rz, scaleX: 1 + sq, scaleY: 1 - sq)

            // 2) o anel abre girando (laranja) e a tinta da marca persegue pela mesma trilha
            let open = E.inOut(E.phase(t, 0.38, 1.35))
            let angle = -420 * (1 - E.outQuint(E.phase(t, 0.38, 1.45)))
            let grow = 0.55 + 0.45 * E.outBack(E.phase(t, 0.38, 1.3), 1.4)
            var ring = logo
            ring.rotate(around: C, degrees: angle, scaleX: grow, scaleY: grow)
            let wide = StrokeStyle(lineWidth: 150, lineCap: .butt)
            if t < 1.6, open > 0 {
                var orange = ring
                orange.clip(to: LogoPaths.ringTrack.trimmedPath(from: 0, to: open).strokedPath(wide))
                orange.fill(LogoPaths.ring, with: .color(juice))
            }
            let inkP = E.inOut(E.phase(t, 0.78, 1.6))
            if inkP > 0 {
                var dark = ring
                dark.clip(to: LogoPaths.ringTrack.trimmedPath(from: 0, to: inkP).strokedPath(wide))
                dark.fill(LogoPaths.ring, with: .color(ink))
            }

            // 3) o brilho risca a laranja
            let pb = E.outCubic(E.phase(t, 1.2, 1.55))
            if pb > 0 {
                var shine = logo
                shine.clip(to: LogoPaths.shineTrack.trimmedPath(from: 0, to: pb).strokedPath(StrokeStyle(lineWidth: 80, lineCap: .butt)))
                shine.fill(LogoPaths.shine, with: .color(ink))
            }

            // 4) a folha brota do talo
            let pf = E.phase(t, 1.3, 1.85)
            let fs = pf <= 0 ? 0 : E.outBack(pf, 2.6)
            if fs > 0 {
                var leaf = logo
                leaf.rotate(around: F, degrees: -70 * (1 - E.outCubic(pf)) + fw, scaleX: fs, scaleY: fs)
                leaf.fill(LogoPaths.leaf, with: .color(ink))
            }
        }
    }
}

/// Curvas de aceleração da animação.
private enum E {
    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    static func phase(_ t: Double, _ a: Double, _ b: Double) -> Double { clamp((t - a) / (b - a)) }
    static func outCubic(_ p: Double) -> Double { 1 - pow(1 - p, 3) }
    static func outQuint(_ p: Double) -> Double { 1 - pow(1 - p, 5) }
    static func inOut(_ p: Double) -> Double { p < 0.5 ? 4 * p * p * p : 1 - pow(-2 * p + 2, 3) / 2 }
    static func outBack(_ p: Double, _ s: Double = 1.7) -> Double { 1 + (s + 1) * pow(p - 1, 3) + s * pow(p - 1, 2) }
    static func spring(_ p: Double, _ freq: Double, _ decay: Double) -> Double { p <= 0 ? 0 : exp(-decay * p) * sin(freq * p) }
}

private extension GraphicsContext {
    /// Gira e escala em volta de um ponto (como rotate(a cx cy) + scale no SVG).
    mutating func rotate(around p: CGPoint, degrees: Double, scaleX: Double, scaleY: Double) {
        translateBy(x: p.x, y: p.y)
        rotate(by: .degrees(degrees))
        scaleBy(x: scaleX, y: scaleY)
        translateBy(x: -p.x, y: -p.y)
    }
}
