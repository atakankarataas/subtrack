import Foundation

/// Turns what people actually type into a price.
///
/// Accepts both "1.299,99" (Turkish) and "1,299.99" (English), plain "59,99"
/// or "59.99", and ignores currency symbols and spaces. Used by both the add
/// and edit screens so they can never disagree about the same input.
nonisolated enum PriceParser {
    static func parse(_ text: String, locale: Locale = .current) -> Double? {
        let allowed = Set("0123456789.,")
        let cleaned = String(text.filter { allowed.contains($0) })
        guard !cleaned.isEmpty else { return nil }

        let dots = cleaned.filter { $0 == "." }.count
        let commas = cleaned.filter { $0 == "," }.count
        let normalized: String

        if dots > 0 && commas > 0 {
            // Both present: whichever comes last is the decimal separator.
            let decimal: Character = cleaned.lastIndex(of: ".")! > cleaned.lastIndex(of: ",")! ? "." : ","
            let grouping: Character = decimal == "." ? "," : "."
            normalized = cleaned
                .filter { $0 != grouping }
                .replacingOccurrences(of: String(decimal), with: ".")
        } else if dots + commas == 0 {
            normalized = cleaned
        } else {
            let separator: Character = dots > 0 ? "." : ","
            let digitsAfter = cleaned.split(separator: separator, omittingEmptySubsequences: false).last?.count ?? 0
            let localeGrouping = Character(locale.groupingSeparator ?? ",")

            // "1.299.000" or, in a locale that groups with ".", "1.299".
            let isGrouping = (dots + commas) > 1 || (digitsAfter == 3 && separator == localeGrouping)

            normalized = isGrouping
                ? cleaned.filter { $0 != separator }
                : cleaned.replacingOccurrences(of: String(separator), with: ".")
        }

        guard let value = Double(normalized), value > 0, value.isFinite else { return nil }
        return (value * 100).rounded() / 100
    }

    /// The text an existing price is shown with in an editable field.
    static func editingText(for value: Double, locale: Locale = .current) -> String {
        value.formatted(
            .number
                .grouping(.never)
                .precision(.fractionLength(0...2))
                .locale(locale)
        )
    }
}
