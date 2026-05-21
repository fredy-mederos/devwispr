//
//  OpenAITranslationServiceTests.swift
//  DevWisprTests
//

import Foundation
import Testing
@testable import DevWispr

@Suite("OpenAITranslationService Tests")
struct OpenAITranslationServiceTests {
    @Test("translation request uses current model from provider")
    @MainActor
    func translationRequestUsesCurrentModelFromProvider() async throws {
        let testID = UUID().uuidString
        TranslationURLProtocolStub.registerHandler(testID: testID) { _ in
            let response = HTTPURLResponse(
                url: URL(string: "https://example.test/v1/responses")!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data("{\"output_text\":\"hola\"}".utf8))
        }

        let client = makeTranslationClient(testID: testID)
        let service = OpenAITranslationService(client: client, modelProvider: { "gpt-4.1-mini" })

        let result = try await service.translate(text: "hello", to: .spanish)

        #expect(result.text == "hola")
        let request = try #require(TranslationURLProtocolStub.requests(for: testID).first)
        let payload = try translationPayload(from: request)
        let resolvedPayload = try #require(payload)
        #expect(resolvedPayload["model"] as? String == "gpt-4.1-mini")
    }

    @Test("changing provider model updates subsequent requests without recreating service")
    @MainActor
    func changingProviderModelUpdatesSubsequentRequests() async throws {
        let testID = UUID().uuidString
        TranslationURLProtocolStub.registerHandler(testID: testID) { _ in
            let response = HTTPURLResponse(
                url: URL(string: "https://example.test/v1/responses")!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data("{\"output_text\":\"ok\"}".utf8))
        }

        var currentModel = "gpt-4o-mini"
        let client = makeTranslationClient(testID: testID)
        let service = OpenAITranslationService(client: client, modelProvider: { currentModel })

        _ = try await service.translate(text: "one", to: .english)
        currentModel = "gpt-4.1-mini"
        _ = try await service.translate(text: "two", to: .english)

        let requests = TranslationURLProtocolStub.requests(for: testID)
        #expect(requests.count == 2)

        let firstPayload = try translationPayload(from: requests[0])
        let secondPayload = try translationPayload(from: requests[1])
        let resolvedFirstPayload = try #require(firstPayload)
        let resolvedSecondPayload = try #require(secondPayload)
        #expect(resolvedFirstPayload["model"] as? String == "gpt-4o-mini")
        #expect(resolvedSecondPayload["model"] as? String == "gpt-4.1-mini")
    }
}

private func makeTranslationClient(testID: String) -> OpenAIClient {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [TranslationURLProtocolStub.self]
    let session = URLSession(configuration: configuration)

    return OpenAIClient(
        configuration: OpenAIClientConfiguration(
            baseURLProvider: { URL(string: "https://example.test/v1/\(testID)")! },
            apiKeyProvider: { "test-key" }
        ),
        session: session
    )
}

private func translationPayload(from request: URLRequest) throws -> [String: Any]? {
    guard let body = requestBodyData(for: request) else { return nil }
    return try JSONSerialization.jsonObject(with: body) as? [String: Any]
}

private func requestBodyData(for request: URLRequest) -> Data? {
    if let body = request.httpBody {
        return body
    }
    guard let stream = request.httpBodyStream else { return nil }
    stream.open()
    defer { stream.close() }

    var result = Data()
    let bufferSize = 16 * 1024
    let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
    defer { buffer.deallocate() }

    while stream.hasBytesAvailable {
        let read = stream.read(buffer, maxLength: bufferSize)
        if read < 0 { return nil }
        if read == 0 { break }
        result.append(buffer, count: read)
    }
    return result
}

private final class TranslationURLProtocolStub: URLProtocol {
    static var handlers: [String: (URLRequest) throws -> (HTTPURLResponse, Data)] = [:]

    private static let lock = NSLock()
    private static var _requests: [URLRequest] = []

    static func reset() {
        lock.lock()
        defer { lock.unlock() }
        _requests = []
        handlers = [:]
    }

    static func registerHandler(
        testID: String,
        handler: @escaping (URLRequest) throws -> (HTTPURLResponse, Data)
    ) {
        lock.lock()
        defer { lock.unlock() }
        handlers[testID] = handler
    }

    static func requests(for testID: String) -> [URLRequest] {
        lock.lock()
        defer { lock.unlock() }
        return _requests.filter { request in
            request.url?.path.contains("/\(testID)/") == true
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.lock()
        Self._requests.append(request)
        Self.lock.unlock()

        do {
            guard
                let path = request.url?.path,
                let testID = path.split(separator: "/").drop(while: { $0 != "v1" }).dropFirst().first.map(String.init)
            else {
                throw URLError(.badURL)
            }
            guard let provider = Self.handlers[testID] else {
                throw URLError(.badServerResponse)
            }
            let (response, data) = try provider(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
