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

    var background: Color {
        Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(darkBackground)
                : UIColor(lightBackground)
        })
    }

    var card: Color {
        Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(red: 0.12, green: 0.12, blue: 0.13, alpha: 1.0)
                : UIColor.white
        })
    }

    var elevatedCard: Color {
        Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(red: 0.16, green: 0.16, blue: 0.18, alpha: 1.0)
                : UIColor.white
        })
    }

    var summary: Color {
        Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(darkSummary)
                : UIColor(lightSummary)
        })
    }

    /// Brighter partner colour for the summary card gradient.
    var summaryHighlight: Color {
        Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(darkSummaryHighlight)
                : UIColor(lightSummaryHighlight)
        })
    }

    /// Used for the summary card and the primary buttons — a flat fill reads
    /// noticeably cheaper than a gentle diagonal gradient.
    var summaryGradient: LinearGradient {
        LinearGradient(
            colors: [summaryHighlight, summary],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var accent: Color {
        switch self {
        case .mint: return Color(red: 0.15, green: 0.74, blue: 0.55)
        case .ocean: return Color(red: 0.16, green: 0.46, blue: 0.95)
        case .sunset: return Color(red: 1.00, green: 0.50, blue: 0.15)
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

    var shadow: Color {
        Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.black.withAlphaComponent(0.25)
                : UIColor.black.withAlphaComponent(0.06)
        })
    }

    private var lightBackground: Color {
        switch self {
        case .mint: return Color(red: 0.94, green: 0.98, blue: 0.96)
        case .ocean: return Color(red: 0.93, green: 0.97, blue: 1.00)
        case .sunset: return Color(red: 1.00, green: 0.96, blue: 0.90)
        case .cherry: return Color(red: 1.00, green: 0.94, blue: 0.95)
        case .lavender: return Color(red: 0.96, green: 0.94, blue: 1.00)
        case .graphite: return Color(red: 0.95, green: 0.95, blue: 0.94)
        }
    }

    private var darkBackground: Color {
        switch self {
        case .mint: return Color(red: 0.05, green: 0.09, blue: 0.08)
        case .ocean: return Color(red: 0.04, green: 0.07, blue: 0.12)
        case .sunset: return Color(red: 0.12, green: 0.07, blue: 0.04)
        case .cherry: return Color(red: 0.12, green: 0.04, blue: 0.06)
        case .lavender: return Color(red: 0.08, green: 0.05, blue: 0.13)
        case .graphite: return Color(red: 0.06, green: 0.06, blue: 0.07)
        }
    }

    private var lightSummary: Color {
        switch self {
        case .mint: return Color(red: 0.08, green: 0.16, blue: 0.20)
        case .ocean: return Color(red: 0.04, green: 0.20, blue: 0.42)
        case .sunset: return Color(red: 0.88, green: 0.36, blue: 0.10)
        case .cherry: return Color(red: 0.62, green: 0.08, blue: 0.16)
        case .lavender: return Color(red: 0.30, green: 0.16, blue: 0.52)
        case .graphite: return Color(red: 0.10, green: 0.10, blue: 0.11)
        }
    }

    private var darkSummary: Color {
        switch self {
        case .mint: return Color(red: 0.10, green: 0.34, blue: 0.27)
        case .ocean: return Color(red: 0.10, green: 0.28, blue: 0.58)
        case .sunset: return Color(red: 0.70, green: 0.28, blue: 0.09)
        case .cherry: return Color(red: 0.52, green: 0.08, blue: 0.15)
        case .lavender: return Color(red: 0.33, green: 0.20, blue: 0.58)
        case .graphite: return Color(red: 0.18, green: 0.18, blue: 0.20)
        }
    }

    private var lightSummaryHighlight: Color {
        switch self {
        case .mint: return Color(red: 0.12, green: 0.30, blue: 0.30)
        case .ocean: return Color(red: 0.08, green: 0.34, blue: 0.62)
        case .sunset: return Color(red: 0.98, green: 0.55, blue: 0.18)
        case .cherry: return Color(red: 0.82, green: 0.16, blue: 0.28)
        case .lavender: return Color(red: 0.46, green: 0.28, blue: 0.74)
        case .graphite: return Color(red: 0.24, green: 0.24, blue: 0.26)
        }
    }

    private var darkSummaryHighlight: Color {
        switch self {
        case .mint: return Color(red: 0.14, green: 0.46, blue: 0.36)
        case .ocean: return Color(red: 0.14, green: 0.40, blue: 0.76)
        case .sunset: return Color(red: 0.86, green: 0.42, blue: 0.14)
        case .cherry: return Color(red: 0.70, green: 0.14, blue: 0.24)
        case .lavender: return Color(red: 0.46, green: 0.30, blue: 0.76)
        case .graphite: return Color(red: 0.30, green: 0.30, blue: 0.33)
        }
    }
}
