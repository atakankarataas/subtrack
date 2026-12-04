import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import subtrack

@MainActor
struct ReminderSchedulingTests {
    private let container = try! ModelContainer(
        for: Subscription.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )

    private func insert(_ name: String, next: Date, cycle: BillingCycle = .monthly, days: [Int] = [1, 3, 7]) -> Subscription {
        let sub = Subscription(name: name, price: 10, priceInTRY: 10, billingCycle: cycle, nextPaymentDate: next, notificationDays: days)
        container.mainContext.insert(sub)
        try! container.mainContext.save()
        return sub
    }

    private func at(_ daysFromNow: Int, hour: Int = 12, from now: Date) -> Date {
        let day = Calendar.current.date(byAdding: .day, value: daysFromNow, to: Calendar.current.startOfDay(for: now))!
        return Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
    }

    @Test func remindersFireAtTenBeforePaymentAndSkipThePast() throws {
        let now = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
        let sub = insert("Spotify", next: at(5, from: now), days: [1, 3, 7])

        let requests = NotificationManager.reminderRequests(for: [sub], now: now)
        let fireDates = requests.compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }

        // The 7-days-before reminder of the first payment is already in the past.
        #expect(fireDates.first == at(2, hour: 10, from: now))
        #expect(fireDates.dropFirst().first == at(4, hour: 10, from: now))
        #expect(fireDates == fireDates.sorted())
        #expect(fireDates.allSatisfy { $0 > now })
        #expect(requests.allSatisfy { $0.content.userInfo["subscriptionKey"] as? String == NotificationManager.stableKey(for: sub) })
    }

    @Test func limitIsSharedAcrossSubscriptions() {
        let now = Date()
        let weekly = insert("Weekly", next: at(10, from: now), cycle: .weekly)
        let yearly = insert("Yearly", next: at(20, from: now), cycle: .yearly)

        let requests = NotificationManager.reminderRequests(for: [weekly, yearly], now: now)
        let yearlyKey = NotificationManager.stableKey(for: yearly)

        #expect(requests.count == 60)
        #expect(Set(requests.map(\.identifier)).count == requests.count, "identifiers must be unique")
        #expect(requests.contains { $0.content.userInfo["subscriptionKey"] as? String == yearlyKey },
                "a busy weekly subscription must not crowd out the yearly one")
    }

    @Test func noDaysMeansNoReminders() {
        let sub = insert("Quiet", next: at(10, from: Date()), days: [])
        #expect(NotificationManager.reminderRequests(for: [sub]).isEmpty)
    }

    @Test func stableKeyIsDeterministicAndDistinct() {
        let a = insert("A", next: Date())
        let b = insert("B", next: Date())
        #expect(NotificationManager.stableKey(for: a) == NotificationManager.stableKey(for: a))
        #expect(NotificationManager.stableKey(for: a) != NotificationManager.stableKey(for: b))
    }
}

