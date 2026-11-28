import AppKit
import Foundation

/// Klient protokołu SSAP telewizorów LG webOS.
/// Główny WebSocket (wss:3001 albo ws:3000) służy do komend tekstowych,
/// osobny "pointer input socket" do przycisków pilota.
@MainActor
final class WebOSClient: ObservableObject {
    enum Status: Equatable {
        case notConfigured
        case disconnected
        case connecting
        case waitingForPairing
        case connected
        case failed(String)
    }

    enum Action {
        case button(String)
        case text(String)
        case delete(Int)
        case submit
    }

    enum ClientError: LocalizedError {
        case notConfigured
        case notConnected
        case timeout
        case tv(String)
        case badResponse

        var errorDescription: String? {
            switch self {
            case .notConfigured: return String(localized: "Nie ustawiono adresu IP telewizora.")
            case .notConnected: return String(localized: "Brak połączenia z telewizorem.")
            case .timeout: return String(localized: "Telewizor nie odpowiedział. Czy jest włączony?")
            case .tv(let msg): return String(localized: "Telewizor zgłosił błąd: \(msg)")
            case .badResponse: return String(localized: "Nieoczekiwana odpowiedź telewizora.")
            }
        }
    }

    @Published private(set) var status: Status
    @Published private(set) var host: String
    @Published private(set) var lastError: String?

    private var clientKey: String?
    private let trust = TrustDelegate()
    private lazy var session = URLSession(configuration: .ephemeral, delegate: trust, delegateQueue: nil)
    private var mainSocket: URLSessionWebSocketTask?
    private var inputSocket: URLSessionWebSocketTask?
    private var pending: [String: CheckedContinuation<[String: Any], Error>] = [:]
    private var counter = 0
    private var generation = 0
    private var connectTask: Task<Void, Error>?
    private var pingTask: Task<Void, Never>?
    private let actions: AsyncStream<Action>.Continuation
    private var errorClearTask: Task<Void, Never>?

    private let defaults = UserDefaults.standard

    init() {
        let (stream, continuation) = AsyncStream.makeStream(of: Action.self)
        actions = continuation
        let savedHost = UserDefaults.standard.string(forKey: "host") ?? ""
        host = savedHost
        clientKey = UserDefaults.standard.string(forKey: "clientKey")
        status = savedHost.isEmpty ? .notConfigured : .disconnected

        // Jedna kolejka akcji: zachowuje kolejność wpisywanych znaków.
        Task { [weak self] in
            for await action in stream {
                await self?.perform(action)
            }
        }

        // Po wybudzeniu Maca stare połączenie jest martwe, łączymy od nowa przy następnej akcji.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.teardown(status: .disconnected)
                try? await self?.ensureConnected()
            }
        }

        if !savedHost.isEmpty {
            Task { try? await self.ensureConnected() }
        }
    }

    // MARK: - API dla interfejsu

    func send(_ action: Action) {
        actions.yield(action)
    }

    /// Ustawia nowy adres i paruje od zera.
    func pair(host newHost: String) {
        let trimmed = newHost.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        teardown(status: .disconnected)
        host = trimmed
        clientKey = nil
        defaults.set(trimmed, forKey: "host")
        defaults.removeObject(forKey: "clientKey")
        Task { try? await ensureConnected() }
    }

    func reconnect() {
        teardown(status: .disconnected)
        Task { try? await ensureConnected() }
    }

    // MARK: - Akcje

    private func perform(_ action: Action) async {
        do {
            try await ensureConnected()
            switch action {
            case .button(let name):
                guard let input = inputSocket else { throw ClientError.notConnected }
                try await input.send(.string("type:button\nname:\(name)\n\n"))
            case .text(let text):
                guard !text.isEmpty else { return }
                try fire("ssap://com.webos.service.ime/insertText", ["text": text, "replace": false])
            case .delete(let count):
                try fire("ssap://com.webos.service.ime/deleteCharacters", ["count": count])
            case .submit:
                try fire("ssap://com.webos.service.ime/sendEnterKey", [:])
            }
        } catch {
            show(error)
        }
    }

    // MARK: - Połączenie

    private func ensureConnected() async throws {
        if status == .connected, mainSocket != nil { return }
        if let task = connectTask { return try await task.value }
        let task = Task { try await self.connect() }
        connectTask = task
        defer { connectTask = nil }
        try await task.value
    }

    private func connect() async throws {
        guard !host.isEmpty else {
            status = .notConfigured
            throw ClientError.notConfigured
        }
        teardown(status: .connecting)
        generation += 1
        let gen = generation
        trust.host = host

        do {
            try await openMainSocket(gen: gen)
            // Część firmware'ów oczekuje tego zapytania przed rejestracją.
            _ = try? await request(uri: "ssap://system/getSystemInfo", timeout: 3)
            try await register()
            try await openInputSocket(gen: gen)
            status = .connected
            lastError = nil
            startPings(gen: gen)
        } catch {
            if gen == generation {
                teardown(status: .failed(Self.describe(error)))
            }
            throw error
        }
    }

    private func openMainSocket(gen: Int) async throws {
        var firstFailure: Error?
        // Nowsze firmware'y wymagają wss na 3001, starsze obsługują tylko ws na 3000.
        for address in ["wss://\(host):3001", "ws://\(host):3000"] {
            guard let url = URL(string: address) else { continue }
            let task = session.webSocketTask(with: url)
            task.maximumMessageSize = 8 * 1024 * 1024
            mainSocket = task
            task.resume()
            receiveMain(task, gen: gen)
            do {
                _ = try await request(type: "hello", id: "hello", uri: nil, timeout: 4)
                return
            } catch {
                firstFailure = firstFailure ?? error
                task.cancel(with: .goingAway, reason: nil)
                mainSocket = nil
            }
        }
        // Błąd z wss jest ważniejszy: ws:3000 nowsze telewizory po prostu zrywają.
        throw firstFailure ?? ClientError.notConnected
    }

    private func register() async throws {
        for signed in [true, false] {
            let payload = Manifest.payload(signed: signed, clientKey: clientKey)
            do {
                // Długi limit czasu: tyle czekamy na akceptację prośby na telewizorze.
                let response = try await request(
                    type: "register", id: "register_\(nextID())", uri: nil,
                    payload: payload, timeout: 90)
                guard response["type"] as? String == "registered" else { throw ClientError.badResponse }
                let body = response["payload"] as? [String: Any]
                if let key = body?["client-key"] as? String, !key.isEmpty {
                    clientKey = key
                    defaults.set(key, forKey: "clientKey")
                }
                guard clientKey != nil else { throw ClientError.badResponse }
                return
            } catch ClientError.tv where signed {
                continue  // firmware odrzucił podpisany manifest, próbujemy bez podpisu
            }
        }
        throw ClientError.badResponse
    }

    private func openInputSocket(gen: Int) async throws {
        let response = try await request(uri: "ssap://com.webos.service.networkinput/getPointerInputSocket")
        guard
            let path = (response["payload"] as? [String: Any])?["socketPath"] as? String,
            let url = URL(string: path)
        else { throw ClientError.badResponse }
        let task = session.webSocketTask(with: url)
        inputSocket = task
        task.resume()
        receiveInput(task, gen: gen)
    }

    private func startPings(gen: Int) {
        pingTask?.cancel()
        pingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                guard let self, gen == self.generation else { return }
                for socket in [self.mainSocket, self.inputSocket].compactMap({ $0 }) {
                    socket.sendPing { [weak self] error in
                        guard error != nil else { return }
                        Task { @MainActor [weak self] in
                            guard let self, gen == self.generation else { return }
                            self.teardown(status: .disconnected)
                        }
                    }
                }
            }
        }
    }

    private func teardown(status newStatus: Status) {
        generation += 1
        pingTask?.cancel()
        pingTask = nil
        mainSocket?.cancel(with: .goingAway, reason: nil)
        inputSocket?.cancel(with: .goingAway, reason: nil)
        mainSocket = nil
        inputSocket = nil
        let waiting = pending
        pending.removeAll()
        for continuation in waiting.values {
            continuation.resume(throwing: ClientError.notConnected)
        }
        status = host.isEmpty ? .notConfigured : newStatus
    }

    // MARK: - Odbieranie

    private func receiveMain(_ task: URLSessionWebSocketTask, gen: Int) {
        Task { [weak self] in
            while true {
                do {
                    let message = try await task.receive()
                    guard let self else { return }
                    if case .string(let text) = message {
                        self.handle(text)
                    }
                } catch {
                    guard let self else { return }
                    if task === self.mainSocket {
                        let waiting = self.pending
                        self.pending.removeAll()
                        for continuation in waiting.values { continuation.resume(throwing: error) }
                        if self.status == .connected { self.teardown(status: .disconnected) }
                    }
                    return
                }
            }
        }
    }

    private func receiveInput(_ task: URLSessionWebSocketTask, gen: Int) {
        Task { [weak self] in
            while true {
                do {
                    _ = try await task.receive()
                } catch {
                    guard let self else { return }
                    if task === self.inputSocket, self.status == .connected {
                        self.teardown(status: .disconnected)
                    }
                    return
                }
            }
        }
    }

    private func handle(_ text: String) {
        guard
            let data = text.data(using: .utf8),
            let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else { return }

        let type = object["type"] as? String ?? ""
        let payload = object["payload"] as? [String: Any]
        var id = object["id"].map { "\($0)" } ?? ""
        // Telewizor odpowiada na hello (a czasem na rejestrację) bez pola id.
        if id.isEmpty {
            switch type {
            case "hello": id = "hello"
            case "registered": id = pending.keys.first { $0.hasPrefix("register_") } ?? ""
            default: break
            }
        }

        // Pierwsza odpowiedź na rejestrację: TV pokazuje prośbę i czeka na użytkownika.
        if type == "response", payload?["pairingType"] as? String == "PROMPT" {
            status = .waitingForPairing
            return
        }

        if let continuation = pending.removeValue(forKey: id) {
            if type == "error" {
                continuation.resume(throwing: ClientError.tv(object["error"] as? String ?? String(localized: "nieznany")))
            } else {
                continuation.resume(returning: object)
            }
        } else if type == "error" {
            // Błąd komendy wysłanej bez czekania, np. tekst bez aktywnego pola w TV.
            show(ClientError.tv(object["error"] as? String ?? String(localized: "nieznany")))
        }
    }

    // MARK: - Wysyłanie

    private func nextID() -> String {
        counter += 1
        return "m\(counter)"
    }

    private func encode(_ message: [String: Any]) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: message)
        return String(decoding: data, as: UTF8.self)
    }

    /// Wysyła komendę i czeka na odpowiedź.
    @discardableResult
    private func request(
        type: String = "request", id: String? = nil, uri: String?,
        payload: [String: Any] = [:], timeout: Double = 10
    ) async throws -> [String: Any] {
        guard let socket = mainSocket else { throw ClientError.notConnected }
        let id = id ?? nextID()
        var message: [String: Any] = ["id": id, "type": type, "payload": payload]
        if let uri { message["uri"] = uri }
        let text = try encode(message)

        return try await withCheckedThrowingContinuation { continuation in
            pending[id] = continuation
            socket.send(.string(text)) { [weak self] error in
                guard let error else { return }
                Task { @MainActor [weak self] in self?.resolve(id, with: error) }
            }
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(timeout))
                self?.resolve(id, with: ClientError.timeout)
            }
        }
    }

    /// Wysyła komendę bez czekania (szybkie pisanie). Błędy wracają przez handle().
    private func fire(_ uri: String, _ payload: [String: Any]) throws {
        guard let socket = mainSocket else { throw ClientError.notConnected }
        let text = try encode(["id": nextID(), "type": "request", "uri": uri, "payload": payload])
        socket.send(.string(text)) { [weak self] error in
            guard let error else { return }
            Task { @MainActor [weak self] in self?.show(error) }
        }
    }

    /// Własny, przetłumaczony komunikat także dla błędów sieci z systemu.
    private static func describe(_ error: Error) -> String {
        guard let urlError = error as? URLError else { return error.localizedDescription }
        switch urlError.code {
        case .networkConnectionLost: return String(localized: "Telewizor zerwał połączenie.")
        case .cannotConnectToHost, .cannotFindHost: return String(localized: "Nie można połączyć się z telewizorem. Czy jest włączony?")
        case .timedOut: return String(localized: "Telewizor nie odpowiedział. Czy jest włączony?")
        case .notConnectedToInternet: return String(localized: "Mac nie jest podłączony do sieci.")
        case .secureConnectionFailed, .serverCertificateUntrusted: return String(localized: "Nie udało się nawiązać szyfrowanego połączenia z telewizorem.")
        default: return String(localized: "Błąd sieci (\(urlError.code.rawValue)).")
        }
    }

    private func resolve(_ id: String, with error: Error) {
        pending.removeValue(forKey: id)?.resume(throwing: error)
    }

    private func show(_ error: Error) {
        lastError = Self.describe(error)
        errorClearTask?.cancel()
        errorClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            self?.lastError = nil
        }
    }
}

/// Telewizor używa certyfikatu self-signed. Akceptujemy go tylko dla adresu naszego TV.
final class TrustDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var _host = ""

    var host: String {
        get { lock.withLock { _host } }
        set { lock.withLock { _host = newValue } }
    }

    func urlSession(
        _ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        evaluate(challenge, completionHandler)
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        evaluate(challenge, completionHandler)
    }

    private func evaluate(
        _ challenge: URLAuthenticationChallenge,
        _ completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let space = challenge.protectionSpace
        if space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
            space.host == host,
            let serverTrust = space.serverTrust
        {
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}
