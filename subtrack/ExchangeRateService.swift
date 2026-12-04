import Foundation

/// Caches the last rate seen for each currency so the app keeps showing sensible
/// numbers when the device is offline, and so a screen full of subscriptions
/// results in one request per currency instead of one per subscription.
private actor RateStore {
    private struct CachedRate {
        let result: ExchangeRateResult
        let isLive: Bool
        let fetchedAt: Date
    }

    private let cacheLifetime: TimeInterval = 6 * 60 * 60
    private let failedRequestLifetime: TimeInterval = 5 * 60
    private var session: [String: CachedRate] = [:]
    private var inFlight: [String: Task<Double?, Never>] = [:]

    func rate(for currency: String, fetch: @escaping @Sendable () async -> Double?) async -> ExchangeRateResult {
        if let cached = session[currency] {
            let lifetime = cached.isLive ? cacheLifetime : failedRequestLifetime

            if Date().timeIntervalSince(cached.fetchedAt) < lifetime {
                return cached.result
            }
        }

        if let existing = inFlight[currency] {
            let value = await existing.value
            return makeResult(value: value, currency: currency)
        }

        let task = Task { await fetch() }
        inFlight[currency] = task

        let value = await task.value
        inFlight[currency] = nil

        let result = makeResult(value: value, currency: currency)
        session[currency] = CachedRate(result: result, isLive: value != nil, fetchedAt: Date())

        if let value {
            ExchangeRateService.persist(value, for: currency)
        }

        return result
    }

    private func makeResult(value: Double?, currency: String) -> ExchangeRateResult {
        if let value {
            return ExchangeRateResult(value: value, freshness: .live)
        }

        return ExchangeRateResult(
            value: ExchangeRateService.lastKnownRate(for: currency),
            freshness: ExchangeRateService.hasStoredRate(for: currency) ? .cached : .fallback
        )
    }

    func clear() {
        session.removeAll()
    }
}

struct ExchangeRateService {
    private static let store = RateStore()

    /// Frankfurter moved to api.frankfurter.dev; the old host only redirects there now.
    private static let hosts = [
        "https://api.frankfurter.dev/v1/latest",
        "https://api.frankfurter.app/latest",
    ]

    static func rateToTRY(from currency: String) async -> Double {
        await rateResultToTRY(from: currency).value
    }

    static func rateResultToTRY(from currency: String) async -> ExchangeRateResult {
        if currency == "TRY" {
            return ExchangeRateResult(value: 1, freshness: .live)
        }

        return await store.rate(for: currency) {
            await fetchRate(for: currency)
        }
    }

    /// Forgets this session's rates so the next lookup hits the network again.
    static func invalidateCache() async {
        await store.clear()
    }

    static func formattedRateText(baseCurrency: String) async -> ExchangeRateDisplay {
        let baseCurrency = DisplayCurrencyOption.validatedCode(baseCurrency)
        var ratesToTRY: [String: Double] = ["TRY": 1.0]
        var freshness: [ExchangeRateFreshness] = []

        await withTaskGroup(of: (String, ExchangeRateResult).self) { group in
            for option in DisplayCurrencyOption.allCases where option.rawValue != "TRY" {
                group.addTask {
                    let result = await rateResultToTRY(from: option.rawValue)
                    return (option.rawValue, result)
                }
            }

            for await (currency, result) in group {
                ratesToTRY[currency] = result.value
                freshness.append(result.freshness)
            }
        }

        let baseRate = ratesToTRY[baseCurrency] ?? lastKnownRate(for: baseCurrency)
        let preferredOrder = ["USD", "EUR", "GBP", "TRY"]

        let text = preferredOrder
            .filter { $0 != baseCurrency }
            .map { currency in
                let sourceRate = ratesToTRY[currency] ?? lastKnownRate(for: currency)
                let convertedRate = sourceRate / baseRate
                let fractionDigits = convertedRate < 0.1 ? 4 : 2
                let value = convertedRate.formatted(
                    .number
                        .precision(.fractionLength(fractionDigits))
                        .locale(AppLanguageOption.current.locale)
                )

                return "\(currency) \(CurrencyHelper.symbol(for: baseCurrency))\(value)"
            }
            .joined(separator: "  •  ")

        return ExchangeRateDisplay(
            text: text,
            usesCachedRates: freshness.contains { $0 != .live }
        )
    }

    /// The most recent rate this device has actually seen, falling back to a
    /// rough constant only on a fresh install with no connection.
    nonisolated static func lastKnownRate(for currency: String) -> Double {
        let stored = UserDefaults.standard.double(forKey: cacheKey(for: currency))

        if stored > 0 {
            return stored
        }

        return fallbackRate(for: currency)
    }

    nonisolated static func hasStoredRate(for currency: String) -> Bool {
        UserDefaults.standard.double(forKey: cacheKey(for: currency)) > 0
    }

    /// Last-resort values, correct as of July 2026. Only reached when the device
    /// has never successfully fetched a rate.
    nonisolated static func fallbackRate(for currency: String) -> Double {
        switch currency {
        case "USD": return 47.36
        case "EUR": return 53.93
        case "GBP": return 62.75
        default: return 1.0
        }
    }

    fileprivate nonisolated static func persist(_ rate: Double, for currency: String) {
        UserDefaults.standard.set(rate, forKey: cacheKey(for: currency))
    }

    private nonisolated static func cacheKey(for currency: String) -> String {
        "cachedRateToTRY_\(currency)"
    }

    private static func fetchRate(for currency: String) async -> Double? {
        for host in hosts {
            guard !Task.isCancelled else { return nil }
            guard let url = URL(string: "\(host)?from=\(currency)&to=TRY") else { continue }
            var request = URLRequest(url: url)
            request.timeoutInterval = 8

            do {
                let (data, response) = try await URLSession.shared.data(for: request)

                guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                    continue
                }

                let decoded = try JSONDecoder().decode(ExchangeRateResponse.self, from: data)

                if let rate = decoded.rates["TRY"], rate > 0 {
                    return rate
                }
            } catch is CancellationError {
                return nil
            } catch {
                continue
            }
        }

        return nil
    }
}

enum ExchangeRateFreshness: Equatable {
    case live
    case cached
    case fallback
}

struct ExchangeRateResult {
    let value: Double
    let freshness: ExchangeRateFreshness
}

struct ExchangeRateDisplay {
    let text: String
    let usesCachedRates: Bool
}

struct ExchangeRateResponse: Decodable {
    let rates: [String: Double]
}
