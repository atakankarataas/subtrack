import SwiftUI

enum AppAppearanceOption: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    func title(language: AppLanguageOption) -> String {
        switch (self, language) {
        case (.system, .english): return "System"
        case (.system, .turkish): return "Sistem"
        case (.light, .english): return "Light"
        case (.light, .turkish): return "Açık"
        case (.dark, .english): return "Dark"
        case (.dark, .turkish): return "Koyu"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
