import Foundation
import Testing
@testable import subtrack

@MainActor
struct RenewalServiceTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func subscription(_ cycle: BillingCycle, next: Date, anchor: Date? = nil) -> Subscription {
        Subscription(name: "Test", price: 10, priceInTRY: 10, billingCycle: cycle, nextPaymentDate: next, billingAnchorDate: anchor)
    }

    @Test func dueTodayIsNotSkipped() {
        let sub = subscription(.monthly, next: date(2026, 3, 10))
        #expect(!RenewalService.renew(sub, now: date(2026, 3, 10), calendar: calendar))
        #expect(sub.nextPaymentDate == date(2026, 3, 10))
    }

    @Test func overdueMonthlyMovesToNextCycle() {
        let sub = subscription(.monthly, next: date(2026, 3, 10))
        #expect(RenewalService.renew(sub, now: date(2026, 3, 11), calendar: calendar))
        #expect(sub.nextPaymentDate == date(2026, 4, 10))
    }

    @Test func skipsSeveralMissedCycles() {
        let sub = subscription(.monthly, next: date(2026, 1, 5))
        RenewalService.renew(sub, now: date(2026, 6, 20), calendar: calendar)
        #expect(sub.nextPaymentDate == date(2026, 7, 5))
    }

    @Test func endOfMonthAnchorSurvivesFebruary() {
        let sub = subscription(.monthly, next: date(2026, 1, 31))
        RenewalService.renew(sub, now: date(2026, 2, 1), calendar: calendar)
        #expect(sub.nextPaymentDate == date(2026, 2, 28))

        RenewalService.renew(sub, now: date(2026, 3, 1), calendar: calendar)
        #expect(sub.nextPaymentDate == date(2026, 3, 31), "should return to the 31st, not drift to the 28th")
    }

    @Test func weeklyAndYearlyCycles() {
        let weekly = subscription(.weekly, next: date(2026, 3, 2))
        RenewalService.renew(weekly, now: date(2026, 3, 17), calendar: calendar)
        #expect(weekly.nextPaymentDate == date(2026, 3, 23))

        let yearly = subscription(.yearly, next: date(2024, 2, 29))
        RenewalService.renew(yearly, now: date(2024, 3, 1), calendar: calendar)
        #expect(yearly.nextPaymentDate == date(2025, 2, 28))
    }

    @Test func upcomingDatesStartAtCurrentPaymentAndKeepAnchor() {
        let sub = subscription(.monthly, next: date(2026, 2, 28), anchor: date(2026, 1, 31))
        let dates = RenewalService.upcomingDates(for: sub, count: 3, calendar: calendar)
        #expect(dates == [date(2026, 2, 28), date(2026, 3, 31), date(2026, 4, 30)])
        #expect(RenewalService.upcomingDates(for: sub, count: 0, calendar: calendar).isEmpty)
    }
}
