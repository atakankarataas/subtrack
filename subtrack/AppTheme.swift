import SwiftUI

enum AppThemeOption: String, CaseIterable, Identifiable {
    case mint
    case ocean
    case sunset
    case cherry
    case lavender
    case graphite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mint: return "Mint"
        case .ocean: return "Ocean"
        case .sunset: return "Sunset"
        case .cherry: return "Cherry"
        case .lavender: return "Lavender"
        case .graphite: return "Graphite"
        }
    }

    // Neutral surfaces for every theme: the app icons bring the colour,
    // the theme only picks the accent.
    var background: Color {
        dynamic(light: UIColor(red: 0.961, green: 0.957, blue: 0.945, alpha: 1),
                dark: UIColor(red: 0.043, green: 0.043, blue: 0.051, alpha: 1))
    }

    var card: Color {
        dynamic(light: .white,
                dark: UIColor(red: 0.098, green: 0.098, blue: 0.11, alpha: 1))
    }

    var elevatedCard: Color {
        dynamic(light: .white,
                dark: UIColor(red: 0.13, green: 0.13, blue: 0.145, alpha: 1))
    }

    /// Page background with a faint wash of the accent at the top, so the
    /// theme is felt on the home screen and not only on buttons.
    var tintedBackground: some View {
        ZStack {
            background
            LinearGradient(
                colors: [accent.opacity(0.16), accent.opacity(0.04), .clear],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.55)
            )
        }
        .ignoresSafeArea()
    }

    var summary: Color { accent }

    var summaryHighlight: Color { accent }

    /// Kept for existing callers; now a flat accent fill.
    var summaryGradient: LinearGradient {
        LinearGradient(colors: [accent, accent], startPoint: .top, endPoint: .bottom)
    }

    /// Text and icons drawn on top of `accent`.
    var onAccent: Color {
        switch self {
        case .mint, .sunset: return Color(red: 0.04, green: 0.09, blue: 0.07)
        default: return .white
        }
    }

    private func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    var accent: Color {
        switch self {
        case .mint: return Color(red: 0.42, green: 0.87, blue: 0.64)
        case .ocean: return Color(red: 0.16, green: 0.46, blue: 0.95)
        case .sunset: return Color(red: 1.00, green: 0.62, blue: 0.30)
        case .cherry: return Color(red: 0.95, green: 0.20, blue: 0.28)
        case .lavender: return Color(red: 0.55, green: 0.32, blue: 0.95)
        case .graphite: return Color(red: 0.42, green: 0.42, blue: 0.45)
        }
    }

    var primaryText: Color {
        Color.primary
    }

    var secondaryText: Color {
        Color.secondary
    }

    var inverseText: Color {
        Color.white
    }

    var subtleFill: Color {
        Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.black.withAlphaComponent(0.06)
        })
    }

    var shadow: Color { .clear }

    var hairline: Color {
        dynamic(light: UIColor.black.withAlphaComponent(0.07),
                dark: UIColor.white.withAlphaComponent(0.07))
    }
}
