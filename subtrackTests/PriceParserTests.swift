import Foundation
import Testing
@testable import subtrack

struct PriceParserTests {
    private let tr = Locale(identifier: "tr_TR")
    private let en = Locale(identifier: "en_US")

    @Test(arguments: [
        ("59,99", 59.99),
        ("59.99", 59.99),
        ("1.299,99", 1299.99),
        ("1,299.99", 1299.99),
        ("₺ 129,90", 129.9),
        ("$9.99", 9.99),
        ("1.299.000", 1_299_000),
        ("100", 100),
    ])
    func parsesCommonInput(text: String, expected: Double) {
        #expect(PriceParser.parse(text, locale: en) == expected)
        #expect(PriceParser.parse(text, locale: tr) == expected)
    }

    @Test func threeDecimalDigitsFollowTheLocaleGroupingSeparator() {
        // "1.299" is 1299 TL in Turkish but 1.299 dollars in English.
        #expect(PriceParser.parse("1.299", locale: tr) == 1299)
        #expect(PriceParser.parse("1.299", locale: en) == 1.3)
        #expect(PriceParser.parse("1,299", locale: en) == 1299)
    }

    @Test(arguments: ["", "abc", "0", "0,00", "₺"])
    func rejectsEmptyOrZero(text: String) {
        #expect(PriceParser.parse(text, locale: en) == nil)
    }

    @Test func editingTextRoundTrips() {
        for locale in [tr, en] {
            for value in [9.99, 129.9, 1299.0, 0.5] {
                let text = PriceParser.editingText(for: value, locale: locale)
                #expect(PriceParser.parse(text, locale: locale) == value, "\(text) in \(locale.identifier)")
            }
        }
    }
}
