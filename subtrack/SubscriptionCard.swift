import SwiftUI

struct SubscriptionCard: View {
    let subscription: Subscription

    @AppStorage("selectedTheme") private var selectedTheme = AppThemeOption.mint.rawValue
    @AppStorage("selectedLanguage") private var selectedLanguage = AppLanguageOption.english.rawValue
    @AppStorage("selectedDisplayCurrency") private var selectedDisplayCurrency = DisplayCurrencyOption.tryCurrency.rawValue

    private var theme: AppThemeOption {
        AppThemeOption(rawValue: selectedTheme) ?? .mint
    }

    private var language: AppLanguageOption {
        AppLanguageOption(rawValue: selectedLanguage) ?? .english
    }

    private var t: AppText {
        AppText(language: language)
    }

    private var displayCurrency: String {
        DisplayCurrencyOption.validatedCode(selectedDisplayCurrency)
    }

    private var displayedPrice: Double {
        CurrencyHelper.convert(
            subscription.price,
            from: subscription.currency,
            to: displayCurrency
        )
    }

    var daysRemaining: Int {
        Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: Date()),
            to: Calendar.current.startOfDay(for: subscription.nextPaymentDate)
        ).day ?? 0
    }

    var paymentText: String {
        t.daysRemaining(daysRemaining)
    }

    var paymentColor: Color {
        if daysRemaining <= 1 {
            return .red
        } else if daysRemaining <= 3 {
            return .orange
        } else if daysRemaining <= 7 {
            return theme.accent
        } else {
            return theme.secondaryText
        }
    }

    /// Highlight the badge only when a payment is actually close.
    private var isUrgent: Bool {
        daysRemaining <= 3
    }

    private var renewalDateText: String {
        subscription.nextPaymentDate.formatted(
            .dateTime.day().month(.abbreviated).locale(language.locale)
        )
    }

    var body: some View {
        HStack(spacing: 14) {
            BrandMarkView(name: subscription.name, size: 46)

            VStack(alignment: .leading, spacing: 4) {
                Text(subscription.name)
                    .font(.headline)
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Text(t.billingCycle(subscription.billingCycleEnum))

                    Text("•")

                    Text(renewalDateText)
                }
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
                .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 5) {
                Text(CurrencyHelper.format(subscription.price, currency: subscription.currency))
                    .font(.headline)
                    .foregroundStyle(theme.primaryText)

                if subscription.currency != displayCurrency {
                    Text("≈ \(CurrencyHelper.format(displayedPrice, currency: displayCurrency))")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }

                Text(paymentText)
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(isUrgent ? .white : paymentColor)
                    .padding(.horizontal, isUrgent ? 8 : 0)
                    .padding(.vertical, isUrgent ? 3 : 0)
                    .background {
                        if isUrgent {
                            Capsule().fill(paymentColor)
                        }
                    }
            }
        }
        .padding(14)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: theme.shadow, radius: 8, y: 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityDescription)
    }

    private var accessibilityDescription: String {
        [
            subscription.name,
            CurrencyHelper.format(subscription.price, currency: subscription.currency),
            subscription.currency == displayCurrency
                ? nil
                : CurrencyHelper.format(displayedPrice, currency: displayCurrency),
            t.billingCycle(subscription.billingCycleEnum),
            paymentText,
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }
}
