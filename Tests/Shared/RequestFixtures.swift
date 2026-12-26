import Foundation

final class RequestFixtures: @unchecked Sendable {
    static let shared = RequestFixtures()
    private let lock = NSLock()
    private var responses: [(status: Int, data: Data, bodyText: String?)] = []
    private var requests: [URLRequest] = []

    func enqueue(status: Int = 200, json: String, whenBodyContains bodyText: String? = nil) {
        lock.withLock { responses.append((status, Data(json.utf8), bodyText)) }
    }

    func receive(_ request: URLRequest) -> (Int, Data) {
        lock.withLock {
            var captured = request
            if captured.httpBody == nil, let stream = captured.httpBodyStream {
                stream.open()
                defer { stream.close() }
                var data = Data()
                var buffer = [UInt8](repeating: 0, count: 4096)
                while stream.hasBytesAvailable {
                    let count = stream.read(&buffer, maxLength: buffer.count)
                    if count <= 0 { break }
                    data.append(buffer, count: count)
                }
                captured.httpBody = data
            }
            requests.append(captured)
            let body = String(decoding: captured.httpBody ?? Data(), as: UTF8.self)
            guard let index = responses.firstIndex(where: { response in
                response.bodyText.map { body.contains($0) } ?? true
            }) else { preconditionFailure("Unexpected request") }
            let response = responses.remove(at: index)
            return (response.status, response.data)
        }
    }

    var lastRequest: URLRequest { lock.withLock { requests.last! } }
    var allRequests: [URLRequest] { lock.withLock { requests } }
    var pendingResponseCount: Int { lock.withLock { responses.count } }
}

final class FixtureProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let (status, data) = RequestFixtures.shared.receive(request)
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}
