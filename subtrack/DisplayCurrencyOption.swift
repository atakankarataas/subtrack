import Foundation

enum DisplayCurrencyOption: String, CaseIterable, Identifiable {
    case tryCurrency = "TRY"
    case usd = "USD"
    case eur = "EUR"
    case gbp = "GBP"

    var id: String { rawValue }

    var symbol: String {
        CurrencyHelper.symbol(for: rawValue)
    }

    var label: String {
        "\(rawValue) \(symbol)"
    }

    static func validatedCode(_ code: String) -> String {
        DisplayCurrencyOption(rawValue: code)?.rawValue ?? DisplayCurrencyOption.tryCurrency.rawValue
    }
}
