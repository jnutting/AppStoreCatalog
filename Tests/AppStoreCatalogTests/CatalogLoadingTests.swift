import Foundation
import Testing
@testable import AppStoreCatalog

/// Serves canned responses for registered URLs, so loading can be tested without a network.
final class StubURLProtocol: URLProtocol {
    enum Stub {
        case success(statusCode: Int, data: Data)
        case failure(URLError.Code)
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var stubs: [URL: Stub] = [:]

    static func setStub(_ stub: Stub, for url: URL) {
        lock.withLock { stubs[url] = stub }
    }

    private static func stub(for url: URL) -> Stub? {
        lock.withLock { stubs[url] }
    }

    override class func canInit(with request: URLRequest) -> Bool {
        request.url.map { stub(for: $0) != nil } ?? false
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url, let stub = Self.stub(for: url) else { return }
        switch stub {
        case .success(let statusCode, let data):
            let response = HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: "HTTP/1.1", headerFields: nil)!
            // Keep the session from caching on its own, so tests only see what the package stores.
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        }
    }

    override func stopLoading() {}
}

@Suite
struct CatalogLoadingTests {
    /// A URL unique to each test, so stubs and cache entries don't collide when tests run in parallel.
    let remoteURL = URL(string: "https://example.com/\(UUID().uuidString)/catalog.json")!
    let cache = URLCache(memoryCapacity: 1_000_000, diskCapacity: 0)
    let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        configuration.urlCache = cache
        session = URLSession(configuration: configuration)
    }

    private func stub(_ stub: StubURLProtocol.Stub) {
        StubURLProtocol.setStub(stub, for: remoteURL)
    }

    private func load(
        resource: String? = "BundledCatalog",
        session: URLSession? = nil,
        cachePolicy: AppStoreCatalog.CatalogCachePolicy = .fallback
    ) async throws -> AppStoreCatalog {
        try await AppStoreCatalog.load(
            from: remoteURL,
            fallbackResource: resource,
            in: .module,
            session: session ?? self.session,
            cachePolicy: cachePolicy
        )
    }

    private func collectUpdates(resource: String? = "BundledCatalog") async -> (catalogs: [AppStoreCatalog], error: Error?) {
        var catalogs: [AppStoreCatalog] = []
        do {
            for try await catalog in AppStoreCatalog.updates(from: remoteURL, fallbackResource: resource, in: .module, session: session) {
                catalogs.append(catalog)
            }
            return (catalogs, nil)
        } catch {
            return (catalogs, error)
        }
    }

    private var hasCachedResponse: Bool {
        cache.cachedResponse(for: URLRequest(url: remoteURL)) != nil
    }

    // MARK: load

    @Test func remoteSuccessIsReturnedAndCached() async throws {
        stub(.success(statusCode: 200, data: exampleJson))
        let catalog = try await load()

        #expect(catalog.productGroups.count == 2)
        #expect(hasCachedResponse)
    }

    @Test func remoteFailureFallsBackToCachedRemote() async throws {
        stub(.success(statusCode: 200, data: exampleJson))
        _ = try await load()

        stub(.failure(.notConnectedToInternet))
        let catalog = try await load()

        #expect(catalog.productGroups.count == 2)
    }

    @Test func remoteFailureWithEmptyCacheFallsBackToBundled() async throws {
        stub(.failure(.notConnectedToInternet))
        let catalog = try await load()

        #expect(catalog.productGroups.first?.title == "Bundled Games")
    }

    @Test func allSourcesFailingWithoutResourceThrowsRemoteError() async throws {
        stub(.failure(.notConnectedToInternet))

        await #expect(throws: URLError.self) {
            _ = try await load(resource: nil)
        }
    }

    @Test func missingBundledResourceThrows() async throws {
        stub(.failure(.notConnectedToInternet))

        await #expect(throws: AppStoreCatalog.LoadError.bundledResourceNotFound("NoSuchCatalog")) {
            _ = try await load(resource: "NoSuchCatalog")
        }
    }

    @Test func resourceNameWithExtensionWorks() async throws {
        stub(.failure(.notConnectedToInternet))
        let catalog = try await load(resource: "BundledCatalog.json")

        #expect(catalog.productGroups.first?.title == "Bundled Games")
    }

    @Test func badStatusCodeFallsBackAndIsNotCached() async throws {
        stub(.success(statusCode: 500, data: exampleJson))
        let catalog = try await load()

        #expect(catalog.productGroups.first?.title == "Bundled Games")
        #expect(!hasCachedResponse)
    }

    @Test func badStatusCodeWithoutResourceThrows() async throws {
        stub(.success(statusCode: 404, data: Data()))

        await #expect(throws: AppStoreCatalog.LoadError.badServerResponse(statusCode: 404)) {
            _ = try await load(resource: nil)
        }
    }

    @Test func invalidURLStringThrows() async throws {
        await #expect(throws: AppStoreCatalog.LoadError.invalidRemoteURL("")) {
            _ = try await AppStoreCatalog.load(from: "", fallbackResource: nil)
        }
    }

    @Test func disabledCachePolicyNeitherWritesNorReads() async throws {
        stub(.success(statusCode: 200, data: exampleJson))
        _ = try await load(cachePolicy: .disabled)
        #expect(!hasCachedResponse)

        // Even with a saved copy present, `.disabled` goes straight to the bundled resource.
        _ = try await load()
        stub(.failure(.notConnectedToInternet))
        let catalog = try await load(cachePolicy: .disabled)
        #expect(catalog.productGroups.first?.title == "Bundled Games")
    }

    @Test func sessionWithoutCacheDoesNotCache() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        configuration.urlCache = nil
        let uncachedSession = URLSession(configuration: configuration)

        stub(.success(statusCode: 200, data: exampleJson))
        _ = try await load(session: uncachedSession)
        stub(.failure(.notConnectedToInternet))
        let catalog = try await load(session: uncachedSession)

        #expect(catalog.productGroups.first?.title == "Bundled Games")
    }

    // MARK: updates

    @Test func updatesYieldsBundledThenRemote() async throws {
        stub(.success(statusCode: 200, data: exampleJson))
        let (catalogs, error) = await collectUpdates()

        #expect(error == nil)
        #expect(catalogs.map(\.productGroups.count) == [1, 2])
    }

    @Test func updatesYieldsCachedFirstAndSkipsIdenticalRemote() async throws {
        stub(.success(statusCode: 200, data: exampleJson))
        _ = try await load()

        let (catalogs, error) = await collectUpdates()

        #expect(error == nil)
        #expect(catalogs.map(\.productGroups.count) == [2])
    }

    @Test func updatesThrowsRemoteErrorAfterYieldingFallback() async throws {
        stub(.failure(.notConnectedToInternet))
        let (catalogs, error) = await collectUpdates()

        #expect(catalogs.map(\.productGroups.count) == [1])
        #expect(error is URLError)
    }

    @Test func updatesThrowsBundledErrorWhenNothingYielded() async throws {
        stub(.failure(.notConnectedToInternet))
        let (catalogs, error) = await collectUpdates(resource: "NoSuchCatalog")

        #expect(catalogs.isEmpty)
        #expect(error as? AppStoreCatalog.LoadError == .bundledResourceNotFound("NoSuchCatalog"))
    }
}
