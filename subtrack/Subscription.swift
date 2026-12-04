import Foundation
import SwiftData

@Model
final class Subscription {
    var name: String
    // Kept for compatibility with the App Store version's persisted schema.
    var emoji: String
    var price: Double
    var currency: String
    var billingCycle: String
    var nextPayment: Date
    var colorHex: String
    var notifyDay1: Bool
    var notifyDay3: Bool
    var notifyDay7: Bool

    // New fields are additive and have safe defaults so the old on-device
    // store can be migrated without changing or deleting its existing columns.
    var priceInTRY: Double = 0
    var exchangeRateToTRY: Double = 1
    var lastRateUpdateDate: Date?

    /// The date the billing cycle is anchored to. Renewals are always calculated
    /// from this date instead of the previous payment date, so a subscription
    /// billed on the 31st stays on the 31st instead of drifting to the 28th
    /// after passing through February.
    var billingAnchorDate: Date?

    init(
        name: String,
        emoji: String = "💳",
        price: Double,
        currency: String = "TRY",
        priceInTRY: Double,
        exchangeRateToTRY: Double = 1.0,
        billingCycle: BillingCycle = .monthly,
        nextPaymentDate: Date = Date(),
        notificationDays: [Int] = [1, 3, 7],
        lastRateUpdateDate: Date? = nil,
        billingAnchorDate: Date? = nil,
        colorHex: String = "#7C6CF0"
    ) {
        self.name = name
        self.emoji = emoji
        self.price = price
        self.currency = currency
        self.billingCycle = billingCycle.rawValue
        self.nextPayment = nextPaymentDate
        self.colorHex = colorHex
        let selectedDays = Set(notificationDays)
        self.notifyDay1 = selectedDays.contains(1)
        self.notifyDay3 = selectedDays.contains(3)
        self.notifyDay7 = selectedDays.contains(7)
        self.priceInTRY = priceInTRY
        self.exchangeRateToTRY = exchangeRateToTRY
        self.lastRateUpdateDate = lastRateUpdateDate
        self.billingAnchorDate = billingAnchorDate ?? nextPaymentDate
    }

    var billingCycleEnum: BillingCycle {
        get { BillingCycle(rawValue: billingCycle) ?? .monthly }
        set { billingCycle = newValue.rawValue }
    }

    var nextPaymentDate: Date {
        get { nextPayment }
        set { nextPayment = newValue }
    }

    var notificationDays: [Int] {
        get {
            var days: [Int] = []
            if notifyDay1 { days.append(1) }
            if notifyDay3 { days.append(3) }
            if notifyDay7 { days.append(7) }
            return days
        }
        set {
            let selectedDays = Set(newValue)
            notifyDay1 = selectedDays.contains(1)
            notifyDay3 = selectedDays.contains(3)
            notifyDay7 = selectedDays.contains(7)
        }
    }

    var monthlyPriceInTRY: Double {
        priceInTRY * billingCycleEnum.cyclesPerMonth
    }
}

enum BillingCycle: String, Codable, CaseIterable {
    case weekly = "Haftalık"
    case monthly = "Aylık"
    case yearly = "Yıllık"

    /// How many billing cycles land in an average month.
    var cyclesPerMonth: Double {
        switch self {
        case .weekly:
            return 52.0 / 12.0
        case .monthly:
            return 1
        case .yearly:
            return 1.0 / 12.0
        }
    }

    /// The offset that moves a date forward by `count` billing cycles.
    func offset(cycles count: Int) -> DateComponents {
        switch self {
        case .weekly:
            return DateComponents(day: 7 * count)
        case .monthly:
            return DateComponents(month: count)
        case .yearly:
            return DateComponents(year: count)
        }
    }
}
