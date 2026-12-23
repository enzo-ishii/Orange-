import SwiftUI

@main
struct OrangeApp: App {
    @State private var session = SessionStore()
    @State private var data = AppData()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(data)
                .tint(Brand.orange)
                .preferredColorScheme(.dark)
        }
    }
}
