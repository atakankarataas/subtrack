import SwiftUI
import SwiftData
import UserNotifications

@main
struct subtrackApp: App {
    @AppStorage("selectedAppearance") private var selectedAppearance = AppAppearanceOption.system.rawValue
    @AppStorage("selectedLanguage") private var selectedLanguage = AppLanguageOption.english.rawValue

    init() {
        // Must be set before launch finishes so a tap on a reminder that
        // cold-starts the app is still delivered to the delegate.
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    private var appearance: AppAppearanceOption {
        AppAppearanceOption(rawValue: selectedAppearance) ?? .system
    }

    private var locale: Locale {
        (AppLanguageOption(rawValue: selectedLanguage) ?? .english).locale
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(appearance.colorScheme)
                .environment(\.locale, locale)
                // The largest accessibility sizes overflow the big totals and
                // sheet headers; beyond this size the layout cannot hold.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .screenshotSeed()
        }
        .modelContainer(for: Subscription.self)
    }
}
