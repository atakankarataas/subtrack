import Foundation
import UserNotifications
import SwiftData

@MainActor
struct NotificationManager {
    /// Leave a few slots free for notifications the app may add in the future.
    /// Candidates are chosen globally by date so the system limit is shared
    /// fairly between all subscriptions instead of being consumed by one item.
    private static let maximumPendingReminders = 60
    private static var queuedOperation: Task<Void, Never>?

    static func authorizationState() async -> NotificationAuthorizationState {
        let settings = await UNUserNotificationCenter.current().settings()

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
                return try await UNUserNotificationCenter.current()
                    .requestAuthorization(options: [.alert, .sound, .badge])
            } catch {
                print("Notification permission error: \(error.localizedDescription)")
                return false
            }
        }
    }

    static func rescheduleAll(in context: ModelContext) {
        do {
            let subscriptions = try context.fetch(FetchDescriptor<Subscription>())
            rescheduleNotifications(for: subscriptions)
        } catch {
            print("Notification fetch error: \(error.localizedDescription)")
        }
    }

    static func rescheduleNotifications(for subscriptions: [Subscription]) {
        let requests = buildRequests(for: subscriptions)
        let identities = subscriptions.map(notificationIdentity)

        enqueue {
            await replaceAllManagedNotifications(matching: identities, with: requests)
        }
    }

    static func removeNotifications(for subscription: Subscription) {
        let identity = notificationIdentity(for: subscription)

        enqueue {
            await replaceNotifications(matching: identity, with: [])
        }
    }

    /// Serializes notification changes. Without this, a slower edit/delete
    /// operation can finish after a newer one and restore stale reminders.
    private static func enqueue(_ operation: @escaping @MainActor () async -> Void) {
        let previous = queuedOperation

        queuedOperation = Task { @MainActor in
            _ = await previous?.value
            guard !Task.isCancelled else { return }
            await operation()
        }
    }

    private static func replaceNotifications(
        matching identity: NotificationIdentity,
        with requests: [UNNotificationRequest]
    ) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let delivered = await center.deliveredNotifications()
        let pendingIdentifiers = pending.map(\.identifier).filter(identity.matches)
        let deliveredIdentifiers = delivered.map(\.request.identifier).filter(identity.matches)

        if !pendingIdentifiers.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: pendingIdentifiers)
        }

        if !deliveredIdentifiers.isEmpty {
            center.removeDeliveredNotifications(withIdentifiers: deliveredIdentifiers)
        }

        for request in requests {
            do {
                try await center.add(request)
            } catch {
                print("Notification scheduling error: \(error.localizedDescription)")
            }
        }
    }

    private static func replaceAllManagedNotifications(
        matching identities: [NotificationIdentity],
        with requests: [UNNotificationRequest]
    ) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let delivered = await center.deliveredNotifications()

        let isManaged: (String) -> Bool = { identifier in
            identifier.contains("-notification-") || identities.contains { $0.matches(identifier) }
        }

        let pendingIdentifiers = pending.map(\.identifier).filter(isManaged)
        let deliveredIdentifiers = delivered.map(\.request.identifier).filter(isManaged)

        if !pendingIdentifiers.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: pendingIdentifiers)
        }

        if !deliveredIdentifiers.isEmpty {
            center.removeDeliveredNotifications(withIdentifiers: deliveredIdentifiers)
        }

        guard await authorizationState() == .enabled else { return }

        for request in requests {
            do {
                try await center.add(request)
            } catch {
                print("Notification scheduling error: \(error.localizedDescription)")
            }
        }
    }

    private static func buildRequests(for subscriptions: [Subscription]) -> [UNNotificationRequest] {
        let language = currentLanguage()
        var candidates: [ScheduledReminder] = []

        for subscription in subscriptions {
            let days = Set(subscription.notificationDays).sorted()
            guard !days.isEmpty else { continue }

            let prefix = identifierPrefix(for: subscription)
            let paymentDates = RenewalService.upcomingDates(
                for: subscription,
                count: schedulingCycleCount(for: subscription.billingCycleEnum)
            )

            for (cycle, paymentDate) in paymentDates.enumerated() {
                for day in days {
                    guard let reminderDay = Calendar.current.date(
                        byAdding: .day,
                        value: -day,
                        to: paymentDate
                    ) else { continue }

                    let content = UNMutableNotificationContent()
                    content.title = notificationTitle(for: subscription, language: language)
                    content.body = notificationBody(for: subscription, day: day, language: language)
                    content.sound = .default

                    var components = Calendar.current.dateComponents([.year, .month, .day], from: reminderDay)
                    components.hour = 10
                    components.minute = 0

                    guard let scheduledDate = Calendar.current.date(from: components),
                          scheduledDate > Date() else { continue }

                    let request = UNNotificationRequest(
                        identifier: "\(prefix)\(day)-\(cycle)",
                        content: content,
                        trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                    )

                    candidates.append(ScheduledReminder(date: scheduledDate, request: request))
                }
            }
        }

        return candidates
            .sorted { $0.date < $1.date }
            .prefix(maximumPendingReminders)
            .map(\.request)
    }

    private static func schedulingCycleCount(for cycle: BillingCycle) -> Int {
        switch cycle {
        case .weekly: return 104
        case .monthly: return 24
        case .yearly: return 4
        }
    }

    /// Shared by scheduling and removal so every reminder belonging to a
    /// subscription can be found, whichever reminder days it used to have.
    private static func identifierPrefix(for subscription: Subscription) -> String {
        "\(subscription.persistentModelID)-notification-"
    }

    private static func notificationIdentity(for subscription: Subscription) -> NotificationIdentity {
        let modelID = "\(subscription.persistentModelID)"

        return NotificationIdentity(
            currentPrefix: "\(modelID)-notification-",
            legacyIdentifiers: Set([1, 3, 7].map { "\(modelID)-\($0)" })
        )
    }

    private static func currentLanguage() -> AppLanguageOption {
        let rawValue = UserDefaults.standard.string(forKey: "selectedLanguage") ?? AppLanguageOption.english.rawValue
        return AppLanguageOption(rawValue: rawValue) ?? .english
    }

    private static func notificationTitle(for subscription: Subscription, language: AppLanguageOption) -> String {
        switch language {
        case .english:
            return "\(subscription.name) is renewing"
        case .turkish:
            return "\(subscription.name) yenileniyor"
        }
    }

    private static func notificationBody(for subscription: Subscription, day: Int, language: AppLanguageOption) -> String {
        let storedCurrency = UserDefaults.standard.string(forKey: "selectedDisplayCurrency")
            ?? DisplayCurrencyOption.tryCurrency.rawValue
        let displayCurrency = DisplayCurrencyOption.validatedCode(storedCurrency)
        let displayedPrice = CurrencyHelper.convert(
            subscription.price,
            from: subscription.currency,
            to: displayCurrency
        )
        let approximation = subscription.currency == displayCurrency ? "" : "≈ "
        let priceText = approximation + CurrencyHelper.format(displayedPrice, currency: displayCurrency)

        switch language {
        case .english:
            if day == 1 {
                return "Your \(priceText) payment is due tomorrow."
            } else {
                return "Your \(priceText) payment is due in \(day) days."
            }
        case .turkish:
            if day == 1 {
                return "Yarın \(priceText) ödeme var."
            } else {
                return "\(day) gün sonra \(priceText) ödeme var."
            }
        }
    }
}

enum NotificationAuthorizationState: Equatable {
    case notDetermined
    case enabled
    case disabled
}

private struct ScheduledReminder {
    let date: Date
    let request: UNNotificationRequest
}

private struct NotificationIdentity: Sendable {
    let currentPrefix: String
    let legacyIdentifiers: Set<String>

    func matches(_ identifier: String) -> Bool {
        identifier.hasPrefix(currentPrefix) || legacyIdentifiers.contains(identifier)
    }
}

private extension UNUserNotificationCenter {
    func settings() async -> UNNotificationSettings {
        await withCheckedContinuation { continuation in
            getNotificationSettings { continuation.resume(returning: $0) }
        }
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        await withCheckedContinuation { continuation in
            getPendingNotificationRequests { continuation.resume(returning: $0) }
        }
    }

    func deliveredNotifications() async -> [UNNotification] {
        await withCheckedContinuation { continuation in
            getDeliveredNotifications { continuation.resume(returning: $0) }
        }
    }
}
