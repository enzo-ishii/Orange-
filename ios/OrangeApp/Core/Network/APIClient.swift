import Foundation

/// Uma rota da API. As rotas ficam em `Endpoints+*.swift` como funções estáticas.
struct Endpoint: Sendable {
    enum Method: String, Sendable { case get = "GET", post = "POST", put = "PUT", patch = "PATCH", delete = "DELETE" }

    var method: Method
    var path: String
    var query: [URLQueryItem] = []
    var body: Data?
    var requiresAuth = true

    /// Rotas adm vêm com "/" na frente; tira para não duplicar a barra depois de /api.
    var relativePath: String { path.hasPrefix("/") ? String(path.dropFirst()) : path }

    init(_ method: Method, _ path: String, query: [URLQueryItem] = [], requiresAuth: Bool = true) {
        self.method = method
        self.path = path
        self.query = query
        self.requiresAuth = requiresAuth
    }

    /// Forma usada pelo módulo adm: corpo já em Data.
    init(method: Method, path: String, body: Data? = nil, query: [URLQueryItem] = [], requiresAuth: Bool = true) {
        self.init(method, path, query: query, requiresAuth: requiresAuth)
        self.body = body
    }

    init<B: Encodable>(_ method: Method, _ path: String, body: B, requiresAuth: Bool = true) {
        self.init(method, path, requiresAuth: requiresAuth)
        self.body = try? APIClient.encoder.encode(body)
    }
}

/// Erro no formato do contrato: `{ "error": { "code", "message", "fields" } }`.
/// O app decide pelo `code`; a `message` já vem em português.
struct APIError: Error, LocalizedError, Decodable, Sendable {
    let code: String
    let message: String
    var fields: [String: String]?
    var retryAfter: Int?

    var errorDescription: String? { message }

    static let offline = APIError(code: "offline", message: "Sem conexão. Confira a internet e tente de novo.")
    static let unknown = APIError(code: "internal", message: "Algo deu errado. Tente de novo em instantes.")

    private struct Wrapper: Decodable { let error: APIError }
    static func decode(_ data: Data) -> APIError? { try? APIClient.decoder.decode(Wrapper.self, from: data).error }
}

/// Cliente HTTP único do app (iOS fala com a mesma API do Android e da web).
actor APIClient {
    static let shared = APIClient()

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private let session: URLSession
    private var token: String?
    /// Chamado quando o servidor responde 401 (sessão vencida): o app volta pro login.
    private var onUnauthenticated: (@Sendable () async -> Void)?

    init(session: URLSession = .shared) {
        self.session = session
        self.token = Keychain.read(Keychain.tokenKey)
    }

    func setToken(_ token: String?) {
        self.token = token
        if let token { Keychain.save(token, for: Keychain.tokenKey) } else { Keychain.delete(Keychain.tokenKey) }
    }

    var hasToken: Bool { token != nil }

    func setUnauthenticatedHandler(_ handler: @escaping @Sendable () async -> Void) {
        onUnauthenticated = handler
    }

    func send<T: Decodable>(_ endpoint: Endpoint, as type: T.Type = T.self) async throws -> T {
        if AppConfig.isDemo {
            let data = try await DemoBackend.shared.respond(to: endpoint)
            return try Self.decoder.decode(T.self, from: data)
        }

        var components = URLComponents(url: AppConfig.apiBaseURL.appendingPathComponent(endpoint.relativePath), resolvingAgainstBaseURL: false)!
        if !endpoint.query.isEmpty { components.queryItems = endpoint.query }

        var request = URLRequest(url: components.url!)
        request.httpMethod = endpoint.method.rawValue
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("ios", forHTTPHeaderField: "X-Client")
        request.setValue(AppConfig.appVersion, forHTTPHeaderField: "X-App-Version")
        if let body = endpoint.body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if endpoint.requiresAuth, let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.offline
        }

        guard let http = response as? HTTPURLResponse else { throw APIError.unknown }
        switch http.statusCode {
        case 200..<300:
            if data.isEmpty || http.statusCode == 204 {
                if let empty = Empty() as? T { return empty }
                return try Self.decoder.decode(T.self, from: Data("{}".utf8)) // ex.: AdminIgnored
            }
            return try Self.decoder.decode(T.self, from: data)
        default:
            var error = APIError.decode(data) ?? .unknown
            if http.statusCode == 429 { error.retryAfter = Int(http.value(forHTTPHeaderField: "Retry-After") ?? "") }
            if http.statusCode == 401, endpoint.requiresAuth {
                setToken(nil)
                await onUnauthenticated?()
            }
            throw error
        }
    }

    /// Baixa um arquivo bruto (ex.: o .pkpass do cartão na Wallet).
    func download(_ endpoint: Endpoint) async throws -> Data {
        if AppConfig.isDemo { throw APIError(code: "not_configured", message: "O cartão na Wallet chega quando a Apple liberar o certificado.") }
        var request = URLRequest(url: AppConfig.apiBaseURL.appendingPathComponent(endpoint.relativePath))
        request.setValue("ios", forHTTPHeaderField: "X-Client")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.decode(data) ?? .unknown
        }
        return data
    }
}
