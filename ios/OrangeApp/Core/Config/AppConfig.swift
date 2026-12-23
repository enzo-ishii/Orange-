import Foundation

/// Configuração do app num lugar só. A URL da API vem do Info.plist (chave ORANGEAPIBaseURL),
/// então a VPS pode trocar o host sem mexer no código.
enum AppConfig {
    static var apiBaseURL: URL {
        let raw = Bundle.main.object(forInfoDictionaryKey: "ORANGEAPIBaseURL") as? String
        return URL(string: raw ?? "https://api-app.bebaorange.com/api")!
    }

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    /// Modo demonstração: dados de exemplo locais, sem servidor.
    /// Liga com o argumento `-demo` (Xcode › Scheme › Arguments) ou em Perfil › Desenvolvedor.
    static var isDemo: Bool {
        get { ProcessInfo.processInfo.arguments.contains("-demo") || UserDefaults.standard.bool(forKey: "orange.demo") }
        set { UserDefaults.standard.set(newValue, forKey: "orange.demo") }
    }

    /// Tela inicial forçada para capturas automáticas (`-screen carteira`).
    static var launchScreen: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screen"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static let supportWhatsApp = "5561900000000" // TODO: número real do suporte
    static let privacyEmail = "privacidade@bebaorange.com"
    static let termsURL = URL(string: "https://bebaorange.com/termos")!
    static let privacyURL = URL(string: "https://bebaorange.com/privacidade")!
    static let termsVersion = "2026-12-v2"
    static let minimumAge = 16
}
