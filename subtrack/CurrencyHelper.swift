import Foundation

struct CurrencyHelper {
    static func symbol(for currency: String) -> String {
        switch currency {
        case "TRY": return "₺"
        case "USD": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        default: return currency
        }
    }

    /// Converts between supported currencies through their cached TRY rates.
    /// Keeping TRY as the internal bridge preserves existing subscription data
    /// while allowing the entire UI to use the user's preferred currency.
    static func convert(
        _ amount: Double,
        from sourceCurrency: String,
        to targetCurrency: String
    ) -> Double {
        if sourceCurrency == targetCurrency {
            return amount
        }

        let sourceRateToTRY = ExchangeRateService.lastKnownRate(for: sourceCurrency)
        let targetRateToTRY = ExchangeRateService.lastKnownRate(for: targetCurrency)

        guard sourceRateToTRY > 0, targetRateToTRY > 0 else {
            return amount
        }

        return amount * sourceRateToTRY / targetRateToTRY
    }

    /// Amount with the currency symbol and grouped thousands, so large totals
    /// read as "₺12,480.00" instead of "₺12480.00".
    static func format(
        _ amount: Double,
        currency: String = "TRY",
        fractionDigits: Int = 2
    ) -> String {
        let value = amount.formatted(
            .number
                .precision(.fractionLength(fractionDigits))
                .grouping(.automatic)
                .locale(AppLanguageOption.current.locale)
        )

        return "\(symbol(for: currency))\(value)"
    }

    /// Rounded form used where space is tight, such as the yearly stat box.
    static func formatRounded(_ amount: Double, currency: String = "TRY") -> String {
        format(amount, currency: currency, fractionDigits: 0)
    }
}
