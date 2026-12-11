import Foundation

/// Stands in for api.rollbar.com in the unit tests, so no test needs a real
/// access token or reaches the network.
///
/// It answers the endpoints the SDK calls with the responses documented at
/// https://docs.rollbar.com/reference:
///
/// - `POST /api/1/item/`: `{"err": 0, "result": {"id": null, "uuid": "…"}}`
/// - `POST /api/1/deploy/`: `{"data": {"deploy_id": 12345}}`
/// - `GET /api/1/deploy/<id>/`: `{"err": 0, "result": <deploy>}`
/// - `GET /api/1/deploys/?page=<n>`: `{"err": 0, "result": {"deploys": [<deploy>], "page": <n>}}`
///
/// A request without an access token gets 401, and any other path gets 404.
/// Every request is recorded, with its body, in `requests`.
///
/// `RollbarTestHelper` installs it the first time a test asks for an access
/// token. Installing registers it for `URLSession.shared`, which is what the
/// SDK uses unless a proxy is configured.
@objc public final class RollbarMockAPI: URLProtocol {

    @objc public static let host = "api.rollbar.com"
    @objc public static let registeredDeployId = 12345

    private static let lock = NSLock()
    private static var installed = false
    private static var recorded: [URLRequest] = []

    /// Routes requests to api.rollbar.com to this mock. Safe to call repeatedly.
    @objc public static func install() {
        lock.lock(); defer { lock.unlock() }
        if !installed {
            URLProtocol.registerClass(RollbarMockAPI.self)
            installed = true
        }
    }

    /// The requests received so far, oldest first, with `httpBody` filled in.
    @objc public static var requests: [URLRequest] {
        lock.lock(); defer { lock.unlock() }
        return recorded
    }

    @objc public static func clearRequests() {
        lock.lock(); defer { lock.unlock() }
        recorded.removeAll()
    }

    // MARK: URLProtocol

    public override class func canInit(with request: URLRequest) -> Bool {
        return request.url?.host == host
    }

    public override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    public override func startLoading() {
        var received = request
        received.httpBody = RollbarMockAPI.body(of: request)
        RollbarMockAPI.lock.lock()
        RollbarMockAPI.recorded.append(received)
        RollbarMockAPI.lock.unlock()

        let (status, json) = RollbarMockAPI.respond(to: received)
        let response = HTTPURLResponse(url: request.url!,
                                       statusCode: status,
                                       httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: try! JSONSerialization.data(withJSONObject: json))
        client?.urlProtocolDidFinishLoading(self)
    }

    public override func stopLoading() {}

    // MARK: Responses

    private static func respond(to request: URLRequest) -> (Int, [String: Any]) {
        guard let url = request.url,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return (400, ["err": 1, "message": "Bad request"])
        }
        let method = (request.httpMethod ?? "GET").uppercased()
        let path = components.path.hasSuffix("/") ? components.path : components.path + "/"
        let query = Dictionary(uniqueKeysWithValues:
            (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })

        guard !accessToken(of: request, query: query).isEmpty else {
            return (401, ["err": 1, "message": "Unauthorized: access token required"])
        }

        switch (method, path) {
        case ("POST", "/api/1/item/"):
            let uuid = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
            return (200, ["err": 0, "result": ["id": NSNull(), "uuid": uuid]])
        case ("POST", "/api/1/deploy/"):
            return (200, ["data": ["deploy_id": registeredDeployId]])
        case ("GET", "/api/1/deploys/"):
            let page = Int(query["page"] ?? "") ?? 1
            return (200, ["err": 0, "result": ["deploys": [deploy(id: registeredDeployId)], "page": page]])
        case ("GET", _) where path.hasPrefix("/api/1/deploy/"):
            let id = path.dropFirst("/api/1/deploy/".count).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            guard let deployId = Int(id) else {
                return (404, ["err": 1, "message": "Deploy not found"])
            }
            return (200, ["err": 0, "result": deploy(id: deployId)])
        default:
            return (404, ["err": 1, "message": "Not found"])
        }
    }

    private static func deploy(id: Int) -> [String: Any] {
        return [
            "id": id,
            "project_id": 1,
            "environment": RollbarTestHelper.getRollbarEnvironment(),
            "revision": "a_revision",
            "local_username": "UnitTestRunner",
            "comment": "a new deploy",
            "start_time": 1700000000,
            "finish_time": 1700000060,
            "status": "succeeded",
        ]
    }

    private static func accessToken(of request: URLRequest, query: [String: String]) -> String {
        if let header = request.value(forHTTPHeaderField: "X-Rollbar-Access-Token"), !header.isEmpty {
            return header
        }
        if let token = query["access_token"], !token.isEmpty {
            return token
        }
        if let body = request.httpBody,
           let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
           let token = json["access_token"] as? String {
            return token
        }
        return ""
    }

    private static func body(of request: URLRequest) -> Data? {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else {
            return nil
        }
        var data = Data()
        stream.open(); defer { stream.close() }
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: buffer.count)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }
}
