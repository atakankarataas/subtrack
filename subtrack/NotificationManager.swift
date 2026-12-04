import Foundation
import UserNotifications
import SwiftData
import os

private let logger = Logger(subsystem: "atakan.subtrack", category: "Notifications")

/// Owns every local notification the app schedules.
///
/// The app only ever schedules payment reminders, so instead of trying to diff
/// individual requests it rebuilds the whole pending set from the database on
/// each change. That keeps reminders correct after edits, deletes, renewals,
/// language/currency changes and upgrades from older versions whose
/// identifiers can no longer be reconstructed.
@MainActor
struct NotificationManager {
    /// iOS keeps at most 64 pending requests per app. Leave a little headroom.
    /// Candidates are chosen globally by date so the limit is shared fairly
    /// between all subscriptions instead of being consumed by one item.
    private static let maximumPendingReminders = 60
    private static let identifierPrefix = "subtrack.reminder."
    private static let reminderHour = 10
    private static var queuedOperation: Task<Void, Never>?

    static func authorizationState() async -> NotificationAuthorizationState {
        let settings = await UNUserNotificationCenter.current().notificationSettings()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .enabled
        case .denied:
            return .disabled
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .disabled
        }
    }

    /// Requests permission only after the user has explicitly selected at least
    /// one reminder, giving the system prompt useful context.
    static func requestPermissionIfNeeded(remindersRequested: Bool) async -> Bool {
        guard remindersRequested else { return false }

        switch await authorizationState() {
        case .enabled:
            return true
        case .disabled:
            return false
        case .notDetermined:
            do {
                // No badge: the app never sets one, so asking for it only makes
                // the permission prompt look more invasive.
                return try await UNUserNotificationCenter.current()
                    .requestAuthorization(options: [.alert, .sound])
            } catch {
                logger.error("Permission error: \(error.localizedDescription, privacy: .public)")
                return false
            }
        }
    }

    /// What the add and edit screens do once a subscription is saved: ask for
    /// permission if it was never asked, reschedule, and surface a hint when
    /// reminders were picked but cannot be delivered.
    static func finishSave(remindersRequested: Bool, in context: ModelContext) async {
        let canNotify = await requestPermissionIfNeeded(remindersRequested: remindersRequested)
        rescheduleAll(in: context)

        if remindersRequested && !canNotify {
            NotificationRouter.shared.showRemindersOffAlertIfNeeded()
        }
    }

    static func rescheduleAll(in context: ModelContext) {
        do {
            let subscriptions = try context.fetch(FetchDescriptor<Subscription>())
            rescheduleNotifications(for: subscriptions)
        } catch {
            logger.error("Fetch error: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Replaces every pending reminder with a fresh set built from `subscriptions`.
    /// Must be given the complete list, not a subset.
    static func rescheduleNotifications(for subscriptions: [Subscription]) {
        // Snapshot on the main actor before any suspension point, so a model
        // deleted while the operation waits in the queue is never touched.
        let snapshots = subscriptions.map(ReminderSnapshot.init)
        let liveKeys = Set(snapshots.map(\.key))

        enqueue {
            await replaceAllReminders(with: snapshots, liveKeys: liveKeys)
        }
    }

    /// Serializes notification changes. Without this, a slower operation can
    /// finish after a newer one and restore stale reminders.
    private static func enqueue(_ operation: @escaping @MainActor () async -> Void) {
        let previous = queuedOperation

        queuedOperation = Task { @MainActor in
            _ = await previous?.value
            await operation()
        }
    }

    private static func replaceAllReminders(
        with snapshots: [ReminderSnapshot],
        liveKeys: Set<String>
    ) async {
        let center = UNUserNotificationCenter.current()

        // Everything pending belongs to us, including identifiers written by
        // older app versions that we can no longer recompute. Clearing all of
        // them is what stops upgraded installs from getting duplicate reminders.
        center.removeAllPendingNotificationRequests()

        // Delivered reminders stay in Notification Center so opening the app
        // does not wipe what the user has not read yet. Only remove the ones
        // for subscriptions that no longer exist, plus legacy-format leftovers.
        let delivered = await center.deliveredNotifications()
        let staleDelivered = delivered
            .map(\.request.identifier)
            .filter { identifier in
                guard let key = subscriptionKey(fromIdentifier: identifier) else {
                    return true
                }
                return !liveKeys.contains(key)
            }

        if !staleDelivered.isEmpty {
            center.removeDeliveredNotifications(withIdentifiers: staleDelivered)
        }

        guard await authorizationState() == .enabled else { return }

        for request in buildRequests(for: snapshots) {
            do {
                try await center.add(request)
            } catch {
                logger.error("Scheduling error: \(error.localizedDescription, privacy: .public)")
            }
        }

        #if DEBUG
        let pending = await center.pendingNotificationRequests()
        let sample = pending
            .compactMap { request -> (Date, String)? in
                guard let date = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() else { return nil }
                return (date, "\(request.content.title) | \(request.content.body)")
            }
            .sorted { $0.0 < $1.0 }
            .prefix(4)
            .map { "\($0.0.formatted(date: .abbreviated, time: .shortened)) → \($0.1)" }
            .joined(separator: "\n")
        logger.notice("Pending reminders: \(pending.count, privacy: .public)\n\(sample, privacy: .public)")
        #endif
    }

    /// The requests that would be scheduled right now. Internal for tests.
    static func reminderRequests(for subscriptions: [Subscription], now: Date = Date()) -> [UNNotificationRequest] {
        buildRequests(for: subscriptions.map(ReminderSnapshot.init), now: now)
    }

    private static func buildRequests(for snapshots: [ReminderSnapshot], now: Date = Date()) -> [UNNotificationRequest] {
        let calendar = Calendar.current
        var candidates: [ReminderCandidate] = []

        for snapshot in snapshots {
            let days = Set(snapshot.notificationDays).sorted()
            guard !days.isEmpty else { continue }

            for (cycle, paymentDate) in snapshot.paymentDates.enumerated() {
                for day in days {
                    guard let reminderDay = calendar.date(byAdding: .day, value: -day, to: paymentDate) else {
                        continue
                    }

                    var components = calendar.dateComponents([.year, .month, .day], from: reminderDay)
                    components.hour = reminderHour
                    components.minute = 0

                    guard let fireDate = calendar.date(from: components), fireDate > now else { continue }

                    candidates.append(
                        ReminderCandidate(
                            fireDate: fireDate,
                            components: components,
                            snapshot: snapshot,
                            day: day,
                            cycle: cycle
                        )
                    )
                }
            }
        }

        // Build notification content only for the reminders that will actually
        // be scheduled, instead of for hundreds of discarded candidates.
        let language = currentLanguage()
        let displayCurrency = currentDisplayCurrency()

        return candidates
            .sorted { $0.fireDate < $1.fireDate }
            .prefix(maximumPendingReminders)
            .map { candidate in
                let content = UNMutableNotificationContent()
                content.title = notificationTitle(for: candidate.snapshot, language: language)
                content.body = notificationBody(
                    for: candidate.snapshot,
                    day: candidate.day,
                    language: language,
                    displayCurrency: displayCurrency
                )
                content.sound = .default
                content.threadIdentifier = candidate.snapshot.key
                content.userInfo = ["subscriptionKey": candidate.snapshot.key]

                return UNNotificationRequest(
                    identifier: "\(identifierPrefix)\(candidate.snapshot.key).\(candidate.day).\(candidate.cycle)",
                    content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: candidate.components, repeats: false)
                )
            }
    }

    private static func subscriptionKey(fromIdentifier identifier: String) -> String? {
        guard identifier.hasPrefix(identifierPrefix) else { return nil }
        let rest = identifier.dropFirst(identifierPrefix.count)
        return rest.split(separator: ".").first.map(String.init)
    }

    private static func schedulingCycleCount(for cycle: BillingCycle) -> Int {
        // Date math only; content is built for the first 60 reminders alone.
        switch cycle {
        case .weekly: return 104
        case .monthly: return 24
        case .yearly: return 4
        }
    }

    private static func currentLanguage() -> AppLanguageOption {
        let rawValue = UserDefaults.standard.string(forKey: "selectedLanguage") ?? AppLanguageOption.english.rawValue
        return AppLanguageOption(rawValue: rawValue) ?? .english
    }

    private static func currentDisplayCurrency() -> String {
        let stored = UserDefaults.standard.string(forKey: "selectedDisplayCurrency")
            ?? DisplayCurrencyOption.tryCurrency.rawValue
        return DisplayCurrencyOption.validatedCode(stored)
    }

    private static func notificationTitle(for snapshot: ReminderSnapshot, language: AppLanguageOption) -> String {
        switch language {
        case .english:
            return "\(snapshot.name) is renewing"
        case .turkish:
            return "\(snapshot.name) yenileniyor"
        }
    }

    private static func notificationBody(
        for snapshot: ReminderSnapshot,
        day: Int,
        language: AppLanguageOption,
        displayCurrency: String
    ) -> String {
        // Show the amount in the currency the subscription is actually billed
        // in: that is what will leave the account. A converted figure is only
        // added as a hint when the user views totals in another currency.
        let billedText = CurrencyHelper.format(snapshot.price, currency: snapshot.currency)
        var priceText = billedText

        if snapshot.currency != displayCurrency {
            let converted = CurrencyHelper.convert(snapshot.price, from: snapshot.currency, to: displayCurrency)
            priceText += " (≈ \(CurrencyHelper.format(converted, currency: displayCurrency)))"
        }

        switch language {
        case .english:
            if day == 1 {
                return "Your \(priceText) payment is due tomorrow."
            } else {
                return "Your \(priceText) payment is due in \(day) days."
            }
        case .turkish:
            if day == 1 {
                return "Yarın \(priceText) ödemen var."
            } else {
                return "\(day) gün sonra \(priceText) ödemen var."
            }
        }
    }

    /// A value copy of everything needed to schedule a subscription's reminders.
    struct ReminderSnapshot {
        let key: String
        let name: String
        let price: Double
        let currency: String
        let notificationDays: [Int]
        let paymentDates: [Date]

        init(_ subscription: Subscription) {
            key = NotificationManager.stableKey(for: subscription)
            name = subscription.name
            price = subscription.price
            currency = subscription.currency
            notificationDays = subscription.notificationDays
            paymentDates = subscription.notificationDays.isEmpty
                ? []
                : RenewalService.upcomingDates(
                    for: subscription,
                    count: NotificationManager.schedulingCycleCount(for: subscription.billingCycleEnum)
                )
        }
    }

    private struct ReminderCandidate {
        let fireDate: Date
        let components: DateComponents
        let snapshot: ReminderSnapshot
        let day: Int
        let cycle: Int
    }

    /// A short identifier for a subscription that survives app relaunches.
    ///
    /// `"\(persistentModelID)"` is a debug description, not an API: its format
    /// is not guaranteed and it can embed values that change between launches.
    /// The encoded identifier is the stable, documented representation.
    static func stableKey(for subscription: Subscription) -> String {
        // Sorted keys: the identifier encodes as a dictionary whose key order
        // otherwise changes from one encode to the next.
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = (try? encoder.encode(subscription.persistentModelID))
            ?? Data(String(describing: subscription.persistentModelID).utf8)

        // FNV-1a, 64 bit: deterministic across launches, unlike `hashValue`.
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in data {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }

        return String(hash, radix: 36)
    }
}

enum NotificationAuthorizationState: Equatable {
    case notDetermined
    case enabled
    case disabled
}
