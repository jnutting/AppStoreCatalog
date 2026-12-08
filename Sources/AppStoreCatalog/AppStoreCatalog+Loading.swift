//
//  AppStoreCatalog+Loading.swift
//  AppStoreCatalog
//

import Foundation

public extension AppStoreCatalog {
    /// Errors thrown while loading a catalog from a remote URL or a bundled resource.
    enum LoadError: Error, Equatable {
        /// The remote URL string couldn't be turned into a `URL`.
        case invalidRemoteURL(String)
        /// The named fallback resource couldn't be found in the bundle.
        case bundledResourceNotFound(String)
        /// The server responded with a non-2xx HTTP status code.
        case badServerResponse(statusCode: Int)
    }

    /// Controls whether successfully fetched remote catalogs are saved to, and read back from, the session's `URLCache`.
    enum CatalogCachePolicy: Sendable {
        /// Always fetch the remote catalog fresh, save each valid response in the session's `URLCache`,
        /// and use the saved copy when the network is unavailable (and as the first value of `updates(from:fallbackResource:in:excluding:session:cachePolicy:)`).
        case fallback
        /// Never read or write the cache. Only the remote resource and the bundled fallback are used.
        ///
        /// The session itself may still cache responses according to the server's HTTP headers; use a session
        /// whose configuration has a `nil` `urlCache` to prevent that too.
        case disabled
    }

    /// Loads a catalog, preferring the remote resource and falling back to the last saved remote copy, then to a bundled resource.
    ///
    /// - Parameters:
    ///   - remoteURL: The location of the catalog JSON on the web.
    ///   - resourceName: The name of a JSON resource in `bundle` to use if the remote catalog can't be loaded, or `nil` for none. If the name has no extension, `json` is assumed.
    ///   - bundle: The bundle containing `resourceName`.
    ///   - identifier: A product identifier to omit from the catalog, typically the current app's.
    ///   - session: The session used to fetch the remote catalog. Its configuration's `urlCache` holds the saved copy; if that's `nil`, nothing is saved.
    ///   - cachePolicy: Whether to save and fall back to the last fetched remote catalog.
    ///
    /// - Throws: If every source fails: the bundled resource's error when `resourceName` was given (e.g. ``LoadError/bundledResourceNotFound(_:)`` or a decoding error), otherwise the remote fetch's error.
    static func load(
        from remoteURL: URL,
        fallbackResource resourceName: String?,
        in bundle: Bundle = .main,
        excluding identifier: String? = nil,
        session: URLSession = .shared,
        cachePolicy: CatalogCachePolicy = .fallback
    ) async throws -> AppStoreCatalog {
        let loader = CatalogLoader(
            remoteURL: remoteURL,
            resourceName: resourceName,
            bundle: bundle,
            identifier: identifier,
            session: session,
            cachePolicy: cachePolicy
        )
        return try await loader.load()
    }

    /// Like `load(from:fallbackResource:in:excluding:session:cachePolicy:)`, taking the remote location as a string.
    ///
    /// - Throws: ``LoadError/invalidRemoteURL(_:)`` if `remoteURLString` isn't a valid URL, plus anything the `URL` variant throws.
    static func load(
        from remoteURLString: String,
        fallbackResource resourceName: String?,
        in bundle: Bundle = .main,
        excluding identifier: String? = nil,
        session: URLSession = .shared,
        cachePolicy: CatalogCachePolicy = .fallback
    ) async throws -> AppStoreCatalog {
        guard let remoteURL = URL(string: remoteURLString) else {
            throw LoadError.invalidRemoteURL(remoteURLString)
        }
        return try await load(
            from: remoteURL,
            fallbackResource: resourceName,
            in: bundle,
            excluding: identifier,
            session: session,
            cachePolicy: cachePolicy
        )
    }

    /// Returns a stream that yields a catalog right away, then an updated one once the remote fetch completes.
    ///
    /// The first value is the last saved remote copy if there is one, otherwise the bundled resource (if any). When the
    /// remote fetch succeeds its catalog is yielded too, unless its data is identical to what was already yielded, and the
    /// stream finishes. If the remote fetch fails, the stream finishes by throwing that error; any value already yielded
    /// remains usable. If nothing could be yielded and the bundled resource failed to load, the stream throws that error instead.
    ///
    /// ```swift
    /// .task {
    ///     do {
    ///         for try await catalog in AppStoreCatalog.updates(from: url, fallbackResource: "MyApps", excluding: myAppId) {
    ///             self.catalog = catalog
    ///         }
    ///     } catch {
    ///         logger.debug("Remote catalog unavailable: \(error)")
    ///     }
    /// }
    /// ```
    ///
    /// The parameters are the same as for `load(from:fallbackResource:in:excluding:session:cachePolicy:)`.
    static func updates(
        from remoteURL: URL,
        fallbackResource resourceName: String?,
        in bundle: Bundle = .main,
        excluding identifier: String? = nil,
        session: URLSession = .shared,
        cachePolicy: CatalogCachePolicy = .fallback
    ) -> AsyncThrowingStream<AppStoreCatalog, Error> {
        let loader = CatalogLoader(
            remoteURL: remoteURL,
            resourceName: resourceName,
            bundle: bundle,
            identifier: identifier,
            session: session,
            cachePolicy: cachePolicy
        )
        return AsyncThrowingStream { continuation in
            let task = Task {
                await loader.streamUpdates(into: continuation)
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Like `updates(from:fallbackResource:in:excluding:session:cachePolicy:)`, taking the remote location as a string.
    ///
    /// If `remoteURLString` isn't a valid URL, the stream finishes immediately by throwing ``LoadError/invalidRemoteURL(_:)``.
    static func updates(
        from remoteURLString: String,
        fallbackResource resourceName: String?,
        in bundle: Bundle = .main,
        excluding identifier: String? = nil,
        session: URLSession = .shared,
        cachePolicy: CatalogCachePolicy = .fallback
    ) -> AsyncThrowingStream<AppStoreCatalog, Error> {
        guard let remoteURL = URL(string: remoteURLString) else {
            return AsyncThrowingStream { $0.finish(throwing: LoadError.invalidRemoteURL(remoteURLString)) }
        }
        return updates(
            from: remoteURL,
            fallbackResource: resourceName,
            in: bundle,
            excluding: identifier,
            session: session,
            cachePolicy: cachePolicy
        )
    }
}

/// Shared implementation behind `AppStoreCatalog.load` and `AppStoreCatalog.updates`.
private struct CatalogLoader: Sendable {
    let remoteURL: URL
    let resourceName: String?
    let bundle: Bundle
    let identifier: String?
    let session: URLSession
    let cachePolicy: AppStoreCatalog.CatalogCachePolicy

    /// The cache used for saved remote copies, or `nil` if caching is off by policy or by the session's configuration.
    private var cache: URLCache? {
        cachePolicy == .fallback ? session.configuration.urlCache : nil
    }

    private var request: URLRequest {
        URLRequest(url: remoteURL, cachePolicy: .reloadIgnoringLocalCacheData)
    }

    func load() async throws -> AppStoreCatalog {
        let remoteError: Error
        do {
            return try await fetchRemote().catalog
        } catch {
            remoteError = error
        }
        try Task.checkCancellation()

        if let cached = cachedRemote() {
            return cached.catalog
        }
        guard let resourceName else {
            throw remoteError
        }
        return try bundled(named: resourceName).catalog
    }

    func streamUpdates(into continuation: AsyncThrowingStream<AppStoreCatalog, Error>.Continuation) async {
        // Yield whatever's available locally first: the saved remote copy, else the bundled resource.
        var yieldedData: Data?
        var bundledError: Error?
        if let cached = cachedRemote() {
            continuation.yield(cached.catalog)
            yieldedData = cached.data
        } else if let resourceName {
            do {
                let local = try bundled(named: resourceName)
                continuation.yield(local.catalog)
                yieldedData = local.data
            } catch {
                bundledError = error
            }
        }

        do {
            let remote = try await fetchRemote()
            if remote.data != yieldedData {
                continuation.yield(remote.catalog)
            }
            continuation.finish()
        } catch {
            if yieldedData == nil, let bundledError {
                continuation.finish(throwing: bundledError)
            } else {
                continuation.finish(throwing: error)
            }
        }
    }

    /// Fetches and decodes the remote catalog, saving the response to the cache only once it has decoded successfully.
    private func fetchRemote() async throws -> (catalog: AppStoreCatalog, data: Data) {
        let request = request
        let (data, response) = try await session.data(for: request)
        if let httpResponse = response as? HTTPURLResponse,
           !(200..<300).contains(httpResponse.statusCode) {
            throw AppStoreCatalog.LoadError.badServerResponse(statusCode: httpResponse.statusCode)
        }
        let catalog = try AppStoreCatalog(data: data, excluding: identifier)
        cache?.storeCachedResponse(CachedURLResponse(response: response, data: data), for: request)
        return (catalog, data)
    }

    /// The last saved remote copy, regardless of age, if there is one and it still decodes.
    private func cachedRemote() -> (catalog: AppStoreCatalog, data: Data)? {
        guard let data = cache?.cachedResponse(for: request)?.data,
              let catalog = try? AppStoreCatalog(data: data, excluding: identifier) else {
            return nil
        }
        return (catalog, data)
    }

    private func bundled(named name: String) throws -> (catalog: AppStoreCatalog, data: Data) {
        let fileExtension = (name as NSString).pathExtension.isEmpty ? "json" : nil
        guard let url = bundle.url(forResource: name, withExtension: fileExtension) else {
            throw AppStoreCatalog.LoadError.bundledResourceNotFound(name)
        }
        let data = try Data(contentsOf: url)
        return (try AppStoreCatalog(data: data, excluding: identifier), data)
    }
}
