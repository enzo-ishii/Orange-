import SwiftUI

/// Abertura: logo creme e "Orange." com o ponto laranja.
struct SplashView: View {
    @State private var appear = false
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 18) {
                OrangeLogo(color: Brand.cream, size: 120)
                    .scaleEffect(appear ? 1 : 0.85)
                (Text("Orange").foregroundStyle(Brand.cream) + Text(".").foregroundStyle(Brand.orange))
                    .font(.brand(40))
            }
            .opacity(appear ? 1 : 0)
        }
        .onAppear { withAnimation(.spring(duration: 0.6)) { appear = true } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Orange")
    }
}
