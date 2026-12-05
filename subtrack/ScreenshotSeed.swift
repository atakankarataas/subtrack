import SwiftUI
import SwiftData

#if DEBUG

/// Debug builds only: launching with `-screenshotSeed` replaces every
/// subscription with a clean sample set for App Store screenshots.
struct ScreenshotSeed: ViewModifier {
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content.task {
            guard ProcessInfo.processInfo.arguments.contains("-screenshotSeed") else { return }
            seed()
        }
    }

    private func seed() {
        try? modelContext.delete(model: Subscription.self)

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func inDays(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: today) ?? today }

        let samples: [(String, Double, String, BillingCycle, Int)] = AppLanguageOption.current == .turkish
            ? [
                ("Netflix", 229.99, "TRY", .monthly, 1),
                ("Spotify", 99.00, "TRY", .monthly, 2),
                ("ChatGPT", 20.00, "USD", .monthly, 5),
                ("YouTube Premium", 79.99, "TRY", .monthly, 6),
                ("iCloud+", 39.99, "TRY", .monthly, 12),
                ("Disney+", 134.99, "TRY", .monthly, 18),
                ("Duolingo", 1399.99, "TRY", .yearly, 41),
                ("Amazon Prime", 69.90, "TRY", .monthly, 24),
            ]
            : [
                ("Netflix", 17.99, "USD", .monthly, 1),
                ("Spotify", 11.99, "USD", .monthly, 2),
                ("ChatGPT", 20.00, "USD", .monthly, 5),
                ("YouTube Premium", 13.99, "USD", .monthly, 6),
                ("iCloud+", 2.99, "USD", .monthly, 12),
                ("Disney+", 9.99, "USD", .monthly, 18),
                ("Duolingo", 59.99, "USD", .yearly, 41),
                ("Amazon Prime", 14.99, "USD", .monthly, 24),
            ]

        for (name, price, currency, cycle, days) in samples {
            modelContext.insert(Subscription(
                name: name,
                price: price,
                currency: currency,
                priceInTRY: price,
                billingCycle: cycle,
                nextPaymentDate: inDays(days),
                notificationDays: [1]
            ))
        }
        try? modelContext.save()
    }
}
#endif

extension View {
    func screenshotSeed() -> some View {
        #if DEBUG
        modifier(ScreenshotSeed())
        #else
        self
        #endif
    }
}
