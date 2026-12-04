import SwiftUI
import SwiftData

@main
struct subtrackApp: App {
    @AppStorage("selectedAppearance") private var selectedAppearance = AppAppearanceOption.system.rawValue
    @AppStorage("selectedLanguage") private var selectedLanguage = AppLanguageOption.english.rawValue

    private var appearance: AppAppearanceOption {
        AppAppearanceOption(rawValue: selectedAppearance) ?? .system
    }

    private var locale: Locale {
        let language = AppLanguageOption(rawValue: selectedLanguage) ?? .english
        return Locale(identifier: language == .turkish ? "tr_TR" : "en_US")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(appearance.colorScheme)
                .environment(\.locale, locale)
        }
        .modelContainer(for: Subscription.self)
    }
}
