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
                LogoIntro(t: t)
            }
            .frame(width: 170, height: 170 * LogoPaths.viewBox.height / LogoPaths.viewBox.width)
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

/// Um quadro da animação no instante `t`. Só mexe em transformações e máscaras de camadas prontas.
struct LogoIntro: View {
    let t: Double
    var ink: Color = Brand.cream
    var juice: Color = Brand.orange

    var body: some View {
        GeometryReader { geo in
            let k = geo.size.width / LogoPaths.viewBox.width
            let C = LogoPaths.center
            let cU = LogoPaths.unit(C)

            // 1) gota de suco
            let pq = E.phase(t, 0, 0.42), ps = E.phase(t, 0.42, 0.7)
            let r = max(0, t < 0.42 ? 70 * E.outBack(pq, 2.2) : 70 * (1 - E.inOut(ps)))
            let dropY = C.y - 260 * (1 - E.outCubic(pq))

            // 2) anel abrindo e girando; a tinta persegue o laranja
            let open = E.inOut(E.phase(t, 0.38, 1.35))
            let inkP = E.inOut(E.phase(t, 0.78, 1.6))
            let angle = -420 * (1 - E.outQuint(E.phase(t, 0.38, 1.45)))
            let grow = 0.55 + 0.45 * E.outBack(E.phase(t, 0.38, 1.3), 1.4)

            // 3) brilho, 4) folha, 5) mexidinha final
            let pb = E.outCubic(E.phase(t, 1.2, 1.55))
            let pf = E.phase(t, 1.3, 1.85)
            let fs = pf <= 0 ? 0 : E.outBack(pf, 2.6)
            let pm = t - 1.95
            let sq = pm > 0 ? E.spring(pm, 15, 3.6) * 0.07 : 0
            let rz = pm > 0 ? E.spring(pm, 10, 3.2) * 3.5 : 0
            let fw = pm > 0 ? E.spring(pm + 0.12, 13, 2.6) * 14 : 0

            ZStack {
                Circle().fill(juice)
                    .frame(width: 2 * r * k, height: 2 * r * k)
                    .position(x: (C.x - LogoPaths.viewBox.minX) * k, y: (dropY - LogoPaths.viewBox.minY) * k)

                ZStack {
                    if t < 1.6 {
                        piece("logo-ring", juice).mask(track(LogoPaths.ringTrack, to: open, width: 150 * k))
                    }
                    piece("logo-ring", ink).mask(track(LogoPaths.ringTrack, to: inkP, width: 150 * k))
                }
                .scaleEffect(grow, anchor: cU)
                .rotationEffect(.degrees(angle), anchor: cU)

                piece("logo-shine", ink).mask(track(LogoPaths.shineTrack, to: pb, width: 80 * k))

                piece("logo-leaf", ink)
                    .scaleEffect(max(fs, 0.001), anchor: LogoPaths.unit(LogoPaths.leafPivot))
                    .rotationEffect(.degrees(-70 * (1 - E.outCubic(pf)) + fw), anchor: LogoPaths.unit(LogoPaths.leafPivot))
                    .opacity(fs > 0 ? 1 : 0)
            }
            .scaleEffect(x: 1 + sq, y: 1 - sq, anchor: LogoPaths.unit(LogoPaths.base))
            .rotationEffect(.degrees(rz), anchor: LogoPaths.unit(LogoPaths.base))
        }
    }

    private func piece(_ name: String, _ color: Color) -> some View {
        Image(uiImage: UIImage(named: name) ?? UIImage())
            .renderingMode(.template).resizable().foregroundStyle(color)
    }

    private func track(_ path: Path, to end: Double, width: CGFloat) -> some View {
        LogoTrack(path: path).trim(from: 0, to: end).stroke(Color.white, style: StrokeStyle(lineWidth: width, lineCap: .butt))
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
