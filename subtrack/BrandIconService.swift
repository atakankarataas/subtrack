import Foundation
import UIKit

/// Finds the real icon for a subscription — Spotify's app icon for "Spotify",
/// Claude's for "Claude" — and caches it on disk forever.
///
/// Source order:
/// 1. A small override table for services whose App Store name differs from
///    what people type, or that have no iPhone app at all.
/// 2. The public iTunes Search API (no key, no account). It returns the app's
///    own 512 px artwork, which is exactly the icon users recognise.
/// 3. Nothing — `BrandMarkView` keeps drawing the local SF Symbol tile.
///
/// Matching is deliberately strict so "Kira" (rent) never turns into some
/// random app called "Kiraz": the app's name has to start with the words the
/// user typed (or vice versa), and generic categories never hit the network.
actor BrandIconService {
    static let shared = BrandIconService()

    /// Set to false (Settings) to keep subscription names fully on-device.
    nonisolated static let enabledDefaultsKey = "fetchBrandIcons"

    private let session: URLSession
    private let directory: URL
    private var inFlight: [String: Task<UIImage?, Never>] = [:]

    /// How long to wait before asking again about a name that had no match.
    private let negativeLifetime: TimeInterval = 7 * 24 * 60 * 60

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 8
        configuration.waitsForConnectivity = false
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        session = URLSession(configuration: configuration)

        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        directory = caches.appendingPathComponent("BrandIcons", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    // MARK: - Public

    /// Synchronous memory-cache lookup so list rows render the icon on the
    /// first frame without flicker once it has been loaded once.
    nonisolated static func cachedImage(for request: BrandIconRequest) -> UIImage? {
        guard request.isEligible else { return nil }
        return BrandIconMemoryCache.shared.image(for: request.key)
    }

    nonisolated static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledDefaultsKey) as? Bool ?? true
    }

    func icon(for request: BrandIconRequest) async -> UIImage? {
        guard Self.isEnabled, request.isEligible else { return nil }

        let key = request.key

        if let image = BrandIconMemoryCache.shared.image(for: key) {
            return image
        }

        if let image = loadFromDisk(key: key) {
            BrandIconMemoryCache.shared.set(image, for: key)
            return image
        }

        if let failedAt = negativeCache[key], Date().timeIntervalSince1970 - failedAt < negativeLifetime {
            return nil
        }

        if let existing = inFlight[key] {
            return await existing.value
        }

        let term = request.searchTerm
        let task = Task { await self.resolve(term: term, key: key) }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil

        if let image {
            BrandIconMemoryCache.shared.set(image, for: key)
        } else if !Task.isCancelled {
            negativeCache[key] = Date().timeIntervalSince1970
        }

        return image
    }

    /// Drops every downloaded icon, e.g. when the user turns the feature off.
    func clearCache() {
        BrandIconMemoryCache.shared.removeAll()
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        negativeCache = [:]
    }

    // MARK: - Resolution

    private func resolve(term: String, key: String) async -> UIImage? {
        let imageURL: URL?

        switch Self.overrides[key] {
        case .domain(let domain)?:
            imageURL = URL(string: "https://www.google.com/s2/favicons?domain=\(domain)&sz=256")
        case .appStore(let searchTerm)?:
            imageURL = await appStoreArtworkURL(term: searchTerm, matchAgainst: searchTerm)
        case nil:
            imageURL = await appStoreArtworkURL(term: term, matchAgainst: term)
        }

        guard let imageURL, let data = await download(imageURL),
              let image = UIImage(data: data),
              image.size.width * image.scale >= 96 else { // reject blurry favicons
            return nil
        }

        try? data.write(to: fileURL(for: key), options: .atomic)
        return image
    }

    private func appStoreArtworkURL(term: String, matchAgainst query: String) async -> URL? {
        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: "software"),
            URLQueryItem(name: "limit", value: "8"),
            URLQueryItem(name: "country", value: Self.storeCountry),
        ]

        guard let url = components?.url, let data = await download(url),
              let response = try? JSONDecoder().decode(ITunesSearchResponse.self, from: data) else {
            return nil
        }

        let queryWords = Self.words(query)
        guard !queryWords.isEmpty else { return nil }

        let match = response.results.first { result in
            Self.isConfidentMatch(appWords: Self.words(result.trackName), queryWords: queryWords)
        }

        guard let artwork = match?.artworkUrl512 ?? match?.artworkUrl100 else { return nil }
        return URL(string: artwork)
    }

    private func download(_ url: URL) async -> Data? {
        do {
            let (data, response) = try await session.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return data
        } catch {
            return nil
        }
    }

    // MARK: - Matching

    /// "Claude by Anthropic" matches "Claude"; "YouTube" matches "YouTube Premium";
    /// "Kiraz Market" does not match "Kira".
    nonisolated static func isConfidentMatch(appWords: [String], queryWords: [String]) -> Bool {
        guard !appWords.isEmpty, !queryWords.isEmpty else { return false }

        if appWords.joined() == queryWords.joined() {
            return true
        }

        if appWords.starts(with: queryWords) {
            return true
        }

        // The user added a plan name: "YouTube Premium", "Netflix Aile".
        // Require the app name to be specific enough to avoid "My" or "Go".
        if queryWords.starts(with: appWords), appWords.joined().count >= 4 {
            return true
        }

        return false
    }

    nonisolated static func words(_ text: String) -> [String] {
        let folded = text
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US"))
            .lowercased()
            .replacingOccurrences(of: "ı", with: "i") // Turkish dotless i does not fold
            .replacingOccurrences(of: "+", with: " plus ")
        return folded
            .map { $0.isLetter || $0.isNumber ? $0 : " " }
            .reduce(into: "") { $0.append($1) }
            .split(separator: " ")
            .map(String.init)
    }

    private nonisolated static var storeCountry: String {
        Locale.current.region?.identifier.lowercased() ?? "us"
    }

    private enum Override {
        case appStore(String)
        case domain(String)
    }

    /// Keys are `BrandCatalog.iconKey` values.
    private nonisolated static let overrides: [String: Override] = [
        "icloud": .domain("icloud.com"),
        "icloudplus": .domain("icloud.com"),
        "appleone": .domain("apple.com"),
        "amazonprime": .appStore("Amazon Prime Video"),
        "prime": .appStore("Amazon Prime Video"),
        "primevideo": .appStore("Amazon Prime Video"),
        "adobe": .domain("adobe.com"),
        "adobecreativecloud": .domain("adobe.com"),
        "xboxgamepass": .appStore("Xbox"),
        "gamepass": .appStore("Xbox"),
        "playstationplus": .appStore("PlayStation App"),
        "psplus": .appStore("PlayStation App"),
        "googleone": .appStore("Google One"),
        "microsoft365": .domain("microsoft365.com"),
        "office365": .domain("microsoft365.com"),
    ]

    // MARK: - Storage

    private func fileURL(for key: String) -> URL {
        directory.appendingPathComponent(key).appendingPathExtension("img")
    }

    private func loadFromDisk(key: String) -> UIImage? {
        guard let data = try? Data(contentsOf: fileURL(for: key)) else { return nil }
        return UIImage(data: data)
    }

    private var negativeCache: [String: TimeInterval] {
        get { UserDefaults.standard.dictionary(forKey: "brandIconMisses") as? [String: TimeInterval] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: "brandIconMisses") }
    }
}

/// What to look up for a subscription name. Built on the main actor, where
/// `BrandCatalog` lives, then handed to the service.
nonisolated struct BrandIconRequest: Sendable, Equatable {
    let key: String
    let searchTerm: String
    let isEligible: Bool
}

extension BrandIconRequest {
    @MainActor
    init(name: String) {
        key = BrandCatalog.iconKey(for: name)
        searchTerm = BrandCatalog.iconSearchTerm(for: name)
        // Generic categories ("Kira", "Spor Salonu") stay on the local tile.
        isEligible = key.count >= 2 && !BrandCatalog.isGenericCategory(name)
    }
}

/// Thread-safe in-memory icon cache shared by the actor and the views.
nonisolated final class BrandIconMemoryCache: @unchecked Sendable {
    static let shared = BrandIconMemoryCache()

    private let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 200
        return cache
    }()

    func image(for key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func set(_ image: UIImage, for key: String) {
        cache.setObject(image, forKey: key as NSString)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

nonisolated private struct ITunesSearchResponse: Decodable {
    let results: [ITunesApp]
}

nonisolated private struct ITunesApp: Decodable {
    let trackName: String
    let artworkUrl512: String?
    let artworkUrl100: String?
}
