import Foundation
import Security

enum PrismAPIError: LocalizedError, PrismRetryAfterProviding {
  case invalidURL
  case invalidResponse
  case server(String)
  case api(code: String, message: String)
  case http(status: Int, code: String, message: String)
  case limited(status: Int, code: String, message: String, retryAfter: TimeInterval)
  /// The server said how to tell the player; everything else follows from it.
  case notice(status: Int, notice: PrismNotice, retryAfter: TimeInterval?)

  var notice: PrismNotice? {
    if case .notice(_, let notice, _) = self { return notice }
    return nil
  }

  var code: String? {
    switch self {
    case .http(_, let code, _), .limited(_, let code, _, _), .api(let code, _): return code
    case .notice(_, let notice, _): return notice.code
    default: return nil
    }
  }
  var isTransientReadFailure: Bool {
    guard let status else { return false }
    return status == 408 || status == 429 || status >= 500
  }
  var status: Int? {
    switch self { case .http(let value, _, _), .limited(let value, _, _, _), .notice(let value, _, _): return value; default: return nil }
  }
  var retryAfter: TimeInterval? {
    if case .limited(_, _, _, let delay) = self { return delay }
    if case .notice(_, _, let delay) = self { return delay }
    return nil
  }
  var isSessionExpired: Bool {
    if code == "TICKET_EXPIRED" || notice?.flow == "expired" { return true }
    guard case .server(let message) = self else { return false }
    return message == "本次会话已失效" || message == "缺少会话凭证"
  }

  var errorDescription: String? {
    if let notice { return notice.body }
    if code == "INSUFFICIENT_BALANCE" {
      return String(localized: "余额不足，请充值后重试")
    }
    switch self {
    case .notice(_, let notice, _):
      return notice.body
    case .invalidURL:
      return String(localized: "PRiSM 地址无效")
    case .invalidResponse:
      return String(localized: "PRiSM 返回的数据无效")
    case .server(let message), .api(_, let message), .http(_, _, let message), .limited(_, _, let message, _):
      return NSLocalizedString(message, value: message, comment: "Server error")
    }
  }
}

final class PrismAPI {
  static let shared = PrismAPI()

  static let defaultOrigin: URL = {
    #if DEBUG
    if let origin = ProcessInfo.processInfo.environment["PRISM_API_ORIGIN"], let url = URL(string: origin), ["localhost", "127.0.0.1"].contains(url.host ?? "") { return url }
    #endif
    return URL(string: "https://link.neri.moe")!
  }()
  let baseURL: URL
  private let session: URLSession
  private let decoder = JSONDecoder()
  private let encoder = JSONEncoder()
  private let reads = PrismReadCache()

  func invalidateReads() async { await reads.clear() }

  init(configuration: URLSessionConfiguration = .default, origin: URL = PrismAPI.defaultOrigin) {
    self.baseURL = origin
    configuration.urlCache = nil
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    configuration.httpCookieAcceptPolicy = .always
    configuration.httpShouldSetCookies = true
    session = URLSession(configuration: configuration)
  }

  func atOrigin(_ origin: URL) -> PrismAPI {
    #if DEBUG
    if ["localhost", "127.0.0.1"].contains(Self.defaultOrigin.host ?? "") { return self }
    #endif
    if baseURL == origin { return self }
    let configuration = session.configuration
    return PrismAPI(configuration: configuration, origin: origin)
  }

  func startMachineSession(shopCode: String, publicId: String) async throws -> MachineSessionResponse {
    var request = try makeRequest(path: "/api/v1/machines/session/start", method: "POST")
    request.httpBody = try encoder.encode(["shopCode": shopCode, "publicId": publicId])
    return try await send(request)
  }

  private func encodedPathSegment(_ raw: String) -> String {
    raw.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/?#%"))) ?? raw
  }

  func shopPage(shopCode: String, view: String = "shop", item: String? = nil, cursor: String? = nil,
                values: [String: Int]? = nil) async throws -> PrismPage {
    var items = [URLQueryItem(name: "view", value: view)]
    if let item, !item.isEmpty { items.append(URLQueryItem(name: "item", value: item)) }
    if let cursor, !cursor.isEmpty { items.append(URLQueryItem(name: "cursor", value: cursor)) }
    if let values, let json = try? JSONSerialization.data(withJSONObject: values, options: .sortedKeys) {
      items.append(URLQueryItem(name: "values", value: String(decoding: json, as: UTF8.self)))
    }
    var query = URLComponents()
    query.queryItems = items
    let suffix = query.percentEncodedQuery.map { "?\($0)" } ?? ""
    return try await request("/api/v1/shops/\(encodedPathSegment(shopCode))/player/page\(suffix)")
  }

  func shopPageAction(
    shopCode: String,
    view: String,
    operationId: String,
    action: String,
    payload: [String: Any]? = nil,
    location: [String: Double]? = nil
  ) async throws -> PrismActionAnswer {
    var body: [String: Any] = ["view": view, "operationId": operationId, "action": action]
    if let payload { body["payload"] = payload }
    if let location { body["location"] = location }
    return try await request("/api/v1/shops/\(encodedPathSegment(shopCode))/player/action", body: body)
  }

  func me() async throws -> MeResponse {
    try await send(makeRequest(path: "/api/v1/me"))
  }

  func cards() async throws -> CardsResponse {
    try await send(makeRequest(path: "/api/v1/cards"))
  }

  func exchangeAppClipAuth(code: String) async throws {
    var request = try makeRequest(path: "/api/v1/appclip/auth/exchange", method: "POST")
    request.httpBody = try encoder.encode(["code": code])
    let _: EmptyResponse = try await send(request)
  }

  func passkeyOptions() async throws -> PasskeyRequestOptions {
    try await send(makeRequest(path: "/api/v1/auth/passkey/options"))
  }

  func passkeyRegistrationOptions() async throws -> PasskeyRegistrationOptions {
    try await send(makeRequest(path: "/api/v1/auth/passkey/register/options"))
  }

  func registerPasskey(_ credential: PasskeyRegistration) async throws {
    struct Body: Encodable { let credential: PasskeyRegistration }
    var request = try makeRequest(path: "/api/v1/auth/passkey/register", method: "POST")
    request.httpBody = try encoder.encode(Body(credential: credential))
    let _: EmptyResponse = try await send(request)
  }

  func loginWithPasskey(_ assertion: PasskeyAssertion) async throws {
    var request = try makeRequest(path: "/api/v1/auth/passkey", method: "POST")
    request.httpBody = try encoder.encode(assertion)
    let _: EmptyResponse = try await send(request)
  }

  /// Opens a short window in which the card put on this cabinet's reader is added to the account.
  func startCardCapture(ticket: String, location: [String: Double]?) async throws -> PrismCardCapture {
    var body: [String: Any] = ["ticket": ticket]
    if let location { body["location"] = location }
    return try await request("/api/v1/devices/session/cards/capture", body: body)
  }

  func cancelCardCapture(captureId: String, ticket: String) async throws {
    let id = captureId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/?#%"))) ?? ""
    let query = ticket.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&=+"))) ?? ""
    let request = try makeRequest(path: "/api/v1/devices/session/cards/capture/\(id)?ticket=\(query)", method: "DELETE")
    let _: EmptyResponse = try await send(request)
  }

  func cardCaptureResult(captureId: String, ticket: String) async throws -> PrismCardCaptureResult {
    let id = captureId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/?#%"))) ?? ""
    let query = ticket.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&=+"))) ?? ""
    return try await request("/api/v1/devices/session/cards/capture/\(id)?ticket=\(query)")
  }

  func webFallbackURL(ticket: String) -> URL? {
    guard var parts = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else { return nil }
    parts.path = "/m"; parts.query = nil
    var fragment = URLComponents()
    fragment.queryItems = [URLQueryItem(name: "ticket", value: ticket)]
    parts.percentEncodedFragment = fragment.percentEncodedQuery
    return parts.url
  }

  /// Ships a Live Activity push token to the server so a visit opened on *another*
  /// channel (admin console, shop bot) can update this phone. The call is scoped to the
  /// shop whose visit the activity shows.
  func registerLiveActivity(
    shopCode: String,
    activityId: String,
    token: String,
    sessionId: String?,
    attributes: [String: Any]
  ) async throws {
    var body: [String: Any] = [
      "activityId": activityId,
      "token": token,
      "environment": Self.liveActivityEnvironment,
      "bundleId": Bundle.main.bundleIdentifier ?? "",
      "attributes": attributes,
    ]
    if let sessionId { body["sessionId"] = sessionId }
    let _: EmptyResponse = try await requestSelfSigned(
      path: "/api/v1/shops/\(shopCode)/player/live-activity/register",
      body: body
    )
  }

  /// Tells the server iOS refused to start the visit's activity, and why: only the phone
  /// knows, and the server otherwise sees a phone that simply shows nothing.
  func reportLiveActivityStartFailure(shopCode: String, sessionId: String, error: String) async throws {
    let _: EmptyResponse = try await requestSelfSigned(
      path: "/api/v1/shops/\(shopCode)/player/live-activity/start-failed",
      body: ["sessionId": sessionId, "error": String(error.prefix(500))]
    )
  }

  /// Retires a token when the activity ends or the player signs out, so a dead activity is
  /// never pushed to.
  func unregisterLiveActivity(shopCode: String, activityId: String) async throws {
    let _: EmptyResponse = try await requestSelfSigned(
      path: "/api/v1/shops/\(shopCode)/player/live-activity/unregister",
      body: ["activityId": activityId]
    )
  }

  /// Registers a device-level push-to-start token so the backend can remotely launch
  /// a Live Activity when a visit begins externally while the app is closed.
  func registerStartToken(
    clientId: String,
    token: String,
    environment: String = PrismAPI.liveActivityEnvironment,
    bundleId: String = Bundle.main.bundleIdentifier ?? ""
  ) async throws {
    let body: [String: Any] = [
      "clientId": clientId,
      "token": token,
      "environment": environment,
      "bundleId": bundleId,
    ]
    let _: EmptyResponse = try await requestSelfSigned(
      path: "/api/v1/me/live-activity/start-token",
      body: body
    )
  }

  /// Retires the device-level push-to-start token on sign-out.
  func unregisterStartToken(clientId: String) async throws {
    var request = try makeRequest(path: "/api/v1/me/live-activity/start-token", method: "DELETE")
    request.httpBody = try encoder.encode(["clientId": clientId])
    let _: EmptyResponse = try await send(request)
  }

  /// Persistent anonymous identifier of this app on this phone, used to tell a user's phones
  /// apart and avoid pushing a phone its own entry. Kept in the Keychain, which outlives the
  /// app: a reinstall stays the same client, instead of leaving a stale one the server keeps
  /// pushing Live Activity starts to. The id an earlier version kept in UserDefaults moves over.
  static let clientId: String = {
    let key = "prism.client-id"
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: key,
      kSecAttrAccount as String: "client",
    ]
    var found: CFTypeRef?
    var lookup = query
    lookup[kSecReturnData as String] = true
    if SecItemCopyMatching(lookup as CFDictionary, &found) == errSecSuccess,
       let data = found as? Data, let existing = String(data: data, encoding: .utf8), !existing.isEmpty {
      return existing
    }
    let id = UserDefaults.standard.string(forKey: key) ?? UUID().uuidString
    var item = query
    item[kSecValueData as String] = Data(id.utf8)
    // Readable when a Live Activity push wakes the app on a locked phone.
    item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
    SecItemAdd(item as CFDictionary, nil)
    UserDefaults.standard.set(id, forKey: key)
    return id
  }()

  /// Debug builds talk to the APNs sandbox; everything else uses production.
  private static var liveActivityEnvironment: String {
    #if DEBUG
    return "sandbox"
    #else
    return "production"
    #endif
  }

  /// POSTs and discards the payload. The envelope is still decoded so a server-side
  /// rejection surfaces as an error instead of a silent success.
  private func requestSelfSigned(path: String, body: [String: Any]) async throws -> EmptyResponse {
    var request = try makeRequest(path: path, method: "POST")
    request.httpBody = try JSONSerialization.data(withJSONObject: body)
    return try await send(request)
  }

  func requestJSON(path: String, body: [String: Any]? = nil, onUploadProgress: (@Sendable (Double) -> Void)? = nil) async throws -> Data {
    var request = try makeRequest(path: path, method: body == nil ? "GET" : "POST")
    if let body { request.httpBody = try JSONSerialization.data(withJSONObject: body) }
    // Separate uploads and receipt submission both need time; keyed receipts still require model review.
    if onUploadProgress != nil || body?["action"] as? String == "gift.purchase" || (request.httpBody?.count ?? 0) > 64_000 { request.timeoutInterval = 120 }
    let (data, response) = try await responseData(for: request, onUploadProgress: onUploadProgress)
    guard let http = response as? HTTPURLResponse else { throw PrismAPIError.invalidResponse }
    guard 200..<300 ~= http.statusCode else {
      throw responseError(data: data, http: http)
    }
    guard let envelope = try JSONSerialization.jsonObject(with: data) as? [String: Any], let payload = envelope["data"] else { throw PrismAPIError.invalidResponse }
    return try JSONSerialization.data(withJSONObject: payload)
  }

  func request<T: Decodable>(_ path: String, body: [String: Any]? = nil, onUploadProgress: (@Sendable (Double) -> Void)? = nil) async throws -> T {
    try decoder.decode(T.self, from: await requestJSON(path: path, body: body, onUploadProgress: onUploadProgress))
  }

  private func responseData(for request: URLRequest, onUploadProgress: (@Sendable (Double) -> Void)? = nil) async throws -> (Data, URLResponse) {
    let path = request.url?.path ?? ""
    let parts = path.split(separator: "/")
    let ttl: TimeInterval?
    if request.httpMethod == "GET", request.url?.query == nil {
      if path == "/api/v1/me" { ttl = 1 }
      else if parts.count >= 4 && parts.prefix(3).map(String.init) == ["api", "v1", "shops"] {
        ttl = parts.count == 4 ? 30 : (parts.count == 6 && parts.suffix(2).map(String.init) == ["player", "me"] ? 1 : nil)
      } else { ttl = nil }
    } else { ttl = nil }
    if let ttl, let key = request.url?.absoluteString {
      return try await reads.read(key: key, ttl: ttl) { [self] in try await uncachedResponseData(for: request) }
    }
    let result = try await uncachedResponseData(for: request, onUploadProgress: onUploadProgress)
    if request.httpMethod != "GET", !path.hasSuffix("/checkout/preview"), !path.hasSuffix("/machines/session/start"),
       !path.hasSuffix("/devices/report"), let http = result.1 as? HTTPURLResponse, 200..<300 ~= http.statusCode { await invalidateReads() }
    return result
  }

  private func uncachedResponseData(for request: URLRequest, onUploadProgress: (@Sendable (Double) -> Void)? = nil) async throws -> (Data, URLResponse) {
    let reported = !(request.url?.path ?? "").hasSuffix("/devices/report")
    var attempt = 1
    while true {
      let startedAt = Date()
      do {
        let progress = onUploadProgress.map { PrismUploadProgress(update: $0) }
        let result = try await session.data(for: request, delegate: progress)
        if reported { PrismPageReport.note(request, since: startedAt, answered: true) }
        return result
      } catch let error as URLError {
        if reported, error.code != .cancelled { PrismPageReport.note(request, since: startedAt, answered: false) }
        guard attempt < 4, Self.isRetryable(request), [.networkConnectionLost, .notConnectedToInternet, .timedOut, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed].contains(error.code) else { throw error }
        // Back from the background the radio can take a few seconds; 0.3 s, 1 s, then 2.5 s.
        let wait: UInt64 = [300_000_000, 1_000_000_000, 2_500_000_000][attempt - 1]
        attempt += 1
        PrismPageReport.noteRetry()
        try await Task.sleep(nanoseconds: wait)
      }
    }
  }

  /// Reads are always safe to repeat. `machines/session/start` is included because a cold
  /// launch regularly loses its first request while the radio is still coming up; that call
  /// only mints an opaque ticket. Billing and device actions stay out so they are never sent twice.
  private static func isRetryable(_ request: URLRequest) -> Bool {
    if request.httpMethod == "GET" { return true }
    let path = request.url?.path ?? ""
    return path.hasSuffix("/checkout/preview") || path.hasSuffix("/machines/session/start")
  }

  /// Word that the page changed, and nothing else; same session, so same sign-in.
  func pageSocket(ticket: String) throws -> URLSessionWebSocketTask {
    var request = try makeRequest(path: "/api/v1/devices/session/ws?ticket=\(ticket.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ticket)&v=2")
    if let url = request.url, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) {
      parts.scheme = parts.scheme == "https" ? "wss" : "ws"
      request.url = parts.url
    }
    return session.webSocketTask(with: request)
  }

  private func makeRequest(path: String, method: String = "GET") throws -> URLRequest {
    guard path.hasPrefix("/api/v1/"), !path.contains(".."), let url = URL(string: path, relativeTo: baseURL)?.absoluteURL, url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port else {
      throw PrismAPIError.invalidURL
    }
    var request = URLRequest(url: url)
    request.httpMethod = method
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    request.setValue(Self.clientId, forHTTPHeaderField: "x-prism-client-id")
    if method != "GET" {
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }
    // From a shop's China Mobile line a new connection to Cloudflare can stall for seconds or forever
    // while another tried a moment later goes straight through, so nothing waits long on one attempt.
    if method == "GET" || path.hasSuffix("/machines/session/start") { request.timeoutInterval = 5 }
    else if path.hasSuffix("/session/action") || path.hasSuffix("/player/action") { request.timeoutInterval = 10 }
    return request
  }

  private func send<Response: Decodable>(_ request: URLRequest) async throws -> Response {
    let (data, response) = try await responseData(for: request)
    guard let httpResponse = response as? HTTPURLResponse else {
      throw PrismAPIError.invalidResponse
    }
    guard 200..<300 ~= httpResponse.statusCode else {
      throw responseError(data: data, http: httpResponse)
    }
    do {
      return try decoder.decode(APIEnvelope<Response>.self, from: data).data
    } catch {
      throw PrismAPIError.invalidResponse
    }
  }

  private func responseError(data: Data, http: HTTPURLResponse) -> PrismAPIError {
    let detail = try? decoder.decode(ServerError.self, from: data).error
    let message = detail?.message ?? "请求失败（\(http.statusCode)）"
    let delay = Self.retryAfter(http.value(forHTTPHeaderField: "Retry-After"))
    if let notice = detail?.notice { return .notice(status: http.statusCode, notice: notice, retryAfter: delay) }
    if let delay {
      return .limited(status: http.statusCode, code: detail?.code ?? "", message: message, retryAfter: delay)
    }
    return .http(status: http.statusCode, code: detail?.code ?? "", message: message)
  }

  static func retryAfter(_ value: String?, now: Date = Date()) -> TimeInterval? {
    guard let value else { return nil }
    if let seconds = Double(value), seconds.isFinite, seconds >= 0 { return seconds }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
    guard let date = formatter.date(from: value) else { return nil }
    return max(0, date.timeIntervalSince(now))
  }
}

/// Shared subscribers never cancel another subscriber's transport. Failed responses are not cached.
private actor PrismReadCache {
  struct Entry { let id: UUID; let task: Task<(Data, URLResponse), Error>; var expires: Date? }
  private var entries: [String: Entry] = [:]
  func clear() { entries.removeAll() }
  func read(key: String, ttl: TimeInterval, load: @escaping @Sendable () async throws -> (Data, URLResponse)) async throws -> (Data, URLResponse) {
    let entry: Entry
    if let existing = entries[key], existing.expires == nil || existing.expires! > Date() { entry = existing }
    else {
      if entries.count >= 100, let oldest = entries.keys.first { entries.removeValue(forKey: oldest) }
      entry = Entry(id: UUID(), task: Task { try await load() }, expires: nil)
      entries[key] = entry
    }
    do {
      let result = try await entry.task.value
      if entries[key]?.id == entry.id {
        if let http = result.1 as? HTTPURLResponse, 200..<300 ~= http.statusCode {
          if entries[key]?.expires == nil { entries[key]?.expires = Date().addingTimeInterval(ttl) }
        } else { entries.removeValue(forKey: key) }
      }
      try Task.checkCancellation()
      return result
    } catch {
      if !(error is CancellationError), entries[key]?.id == entry.id { entries.removeValue(forKey: key) }
      throw error
    }
  }
}

struct PrismReadBackoff {
  private(set) var failures = 0
  private(set) var nextReadAt = Date.distantPast
  func remaining(now: Date = Date()) -> TimeInterval { max(0, nextReadAt.timeIntervalSince(now)) }
  mutating func succeed() { failures = 0; nextReadAt = .distantPast }
  mutating func fail(retryAfter: TimeInterval? = nil, now: Date = Date(), random: Double = Double.random(in: 0...1)) {
    failures = min(5, failures + 1)
    let base: [TimeInterval] = [5, 10, 20, 30, 60]
    let delay = max(retryAfter ?? 0, min(60, base[failures - 1] * (0.85 + random * 0.3)))
    nextReadAt = now.addingTimeInterval(delay)
  }
}

private struct ServerError: Decodable {
  let error: Detail
  struct Detail: Decodable { let code: String; let message: String; var notice: PrismNotice? = nil }
}

private struct APIEnvelope<T: Decodable>: Decodable { let data: T }

/// How a scanned page fares on this phone's network, one row per visit: the same report the web page
/// sends. What cannot be delivered waits for the next visit, because a network bad enough to matter is
/// one where sending the report fails too. Nothing in it identifies the player.
@MainActor
final class PrismPageReport {
  static let shared = PrismPageReport()
  private static let storeKey = "prism.pageReports"
  /// Told when an attempt got no answer and another is starting.
  var onRetry: (() -> Void)?

  private struct Visit {
    let id = UUID().uuidString
    let startedAt = Date()
    var openMs: Int?
    var openFailed = false
    var reads = 0, readFailures = 0, readMs = 0, readMaxMs = 0
    var actions = 0, actionFailures = 0, actionMs = 0, actionMaxMs = 0
    var socketConnectMs: Int?
    var socketDrops = 0

    var json: [String: Any] {
      func orNull(_ value: Int?) -> Any { value.map { $0 as Any } ?? NSNull() }
      return [
        "id": id, "client": "clip", "openMs": orNull(openMs), "openFailed": openFailed,
        "documentMs": NSNull(), "documentConnectMs": NSNull(), "apiConnectMs": NSNull(),
        "reads": reads, "readFailures": readFailures, "readMs": readMs, "readMaxMs": readMaxMs,
        "actions": actions, "actionFailures": actionFailures, "actionMs": actionMs, "actionMaxMs": actionMaxMs,
        "socketConnectMs": orNull(socketConnectMs), "socketDrops": socketDrops,
      ]
    }
  }

  private var visit: Visit?
  private var publicId: String?

  func start(publicId: String) {
    visit = Visit()
    self.publicId = publicId
  }

  func opened() {
    guard var current = visit, current.openMs == nil else { return }
    current.openMs = Int(Date().timeIntervalSince(current.startedAt) * 1000)
    visit = current
  }

  func openFailed() { visit?.openFailed = true }
  func socketOpened(since: Date) { if visit?.socketConnectMs == nil { visit?.socketConnectMs = Int(Date().timeIntervalSince(since) * 1000) } }
  func socketDropped() { visit?.socketDrops += 1 }

  nonisolated static func note(_ request: URLRequest, since: Date, answered: Bool) {
    let ms = Int(Date().timeIntervalSince(since) * 1000), read = request.httpMethod == "GET"
    Task { @MainActor in shared.count(read: read, ms: ms, answered: answered) }
  }

  nonisolated static func noteRetry() {
    Task { @MainActor in shared.onRetry?() }
  }

  private func count(read: Bool, ms: Int, answered: Bool) {
    guard var current = visit else { return }
    if read {
      current.reads += 1; current.readMs += ms; current.readMaxMs = max(current.readMaxMs, ms)
      if !answered { current.readFailures += 1 }
    } else {
      current.actions += 1; current.actionMs += ms; current.actionMaxMs = max(current.actionMaxMs, ms)
      if !answered { current.actionFailures += 1 }
    }
    visit = current
  }

  /// Sends this visit and whatever earlier ones could not be delivered. The visit keeps its id and
  /// counting, so sending again later updates the same row.
  func flush(api: PrismAPI) async {
    guard let publicId else { return }
    let waiting = (UserDefaults.standard.data(forKey: Self.storeKey)
      .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [[String: Any]] }) ?? []
    let visits = Array((waiting + (visit.map { [$0.json] } ?? [])).suffix(5))
    guard !visits.isEmpty else { return }
    do {
      _ = try await api.requestJSON(path: "/api/v1/devices/report", body: ["publicId": publicId, "visits": visits])
      UserDefaults.standard.removeObject(forKey: Self.storeKey)
    } catch {
      if let data = try? JSONSerialization.data(withJSONObject: visits) { UserDefaults.standard.set(data, forKey: Self.storeKey) }
    }
  }
}

/// URLSession's actual request-body byte counts, independent of the server's response time.
private final class PrismUploadProgress: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
  let update: @Sendable (Double) -> Void
  init(update: @escaping @Sendable (Double) -> Void) { self.update = update }

  func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
                  totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
    guard totalBytesExpectedToSend > 0 else { return }
    update(min(1, Double(totalBytesSent) / Double(totalBytesExpectedToSend)))
  }
}
