import Foundation
import SwiftData

/// Moves subscriptions to their next payment date once the current one has passed.
///
/// A subscription that renewed on July 28th rolls over to August 28th by itself,
/// even if the app was not opened for several cycles.
struct RenewalService {
    /// Upper bound on how many cycles a single renewal may skip. Guards the
    /// search loop if a subscription carries an unexpected anchor date.
    private static let maximumCycles = 2_600

    /// Rolls every overdue subscription forward and reschedules its reminders.
    /// - Returns: the number of subscriptions that renewed.
    @discardableResult
    static func renewAll(
        _ subscriptions: [Subscription],
        in context: ModelContext,
        now: Date = Date()
    ) -> Int {
        var renewed: [Subscription] = []
        var didBackfillAnchor = false

        for subscription in subscriptions {
            if subscription.billingAnchorDate == nil {
                subscription.billingAnchorDate = subscription.nextPaymentDate
                didBackfillAnchor = true
            }

            if renew(subscription, now: now) {
                renewed.append(subscription)
            }
        }

        if !renewed.isEmpty || didBackfillAnchor {
            do {
                try context.save()
            } catch {
                print("Renewal save error: \(error.localizedDescription)")
            }
        }

        if !renewed.isEmpty {
            NotificationManager.rescheduleNotifications(for: subscriptions)
        }

        return renewed.count
    }

    /// Advances a single subscription if its payment date is in the past.
    /// The payment day itself is not skipped — a subscription due today stays due today.
    @discardableResult
    static func renew(
        _ subscription: Subscription,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        let today = calendar.startOfDay(for: now)

        guard calendar.startOfDay(for: subscription.nextPaymentDate) < today else {
            return false
        }

        let anchor = subscription.billingAnchorDate ?? subscription.nextPaymentDate

        guard let next = nextDate(
            onOrAfter: today,
            anchor: anchor,
            cycle: subscription.billingCycleEnum,
            calendar: calendar
        ) else {
            return false
        }

        subscription.billingAnchorDate = anchor
        subscription.nextPaymentDate = next

        return true
    }

    /// The payment dates a subscription will hit next, starting with its current one.
    static func upcomingDates(
        for subscription: Subscription,
        count: Int,
        calendar: Calendar = .current
    ) -> [Date] {
        guard count > 0 else { return [] }

        let anchor = subscription.billingAnchorDate ?? subscription.nextPaymentDate
        let cycle = subscription.billingCycleEnum
        let target = calendar.startOfDay(for: subscription.nextPaymentDate)
        let firstCycle = cycleIndex(reaching: target, anchor: anchor, cycle: cycle, calendar: calendar)

        return (0..<count).compactMap {
            calendar.date(byAdding: cycle.offset(cycles: firstCycle + $0), to: anchor)
        }
    }

    /// The first date on or after `day` that lands on the subscription's cycle.
    private static func nextDate(
        onOrAfter day: Date,
        anchor: Date,
        cycle: BillingCycle,
        calendar: Calendar
    ) -> Date? {
        var cycles = 1

        while cycles <= maximumCycles {
            guard let candidate = calendar.date(byAdding: cycle.offset(cycles: cycles), to: anchor) else {
                break
            }

            if calendar.startOfDay(for: candidate) >= day {
                return candidate
            }

            cycles += 1
        }

        // Anchor is implausibly far in the past: fall back to one cycle from today
        // so the subscription never stays stuck in the overdue state.
        return calendar.date(byAdding: cycle.offset(cycles: 1), to: day)
    }

    /// How many cycles past the anchor the given date sits.
    private static func cycleIndex(
        reaching day: Date,
        anchor: Date,
        cycle: BillingCycle,
        calendar: Calendar
    ) -> Int {
        var cycles = 0

        while cycles <= maximumCycles {
            guard let candidate = calendar.date(byAdding: cycle.offset(cycles: cycles), to: anchor) else {
                break
            }

            if calendar.startOfDay(for: candidate) >= day {
                return cycles
            }

            cycles += 1
        }

        return 0
    }
}
