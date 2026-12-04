import SwiftUI

/// Everything needed to draw a subscription's mark locally: no network, no
/// blurry favicons, crisp at any size.
struct BrandMark {
    let symbol: String?
    let monogram: String
    let colors: [Color]

    var gradient: LinearGradient {
        LinearGradient(
            colors: colors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var tint: Color {
        colors.first ?? .gray
    }
}

/// Maps a subscription name to its brand mark and canonical spelling.
struct BrandCatalog {
    private struct Entry {
        let keywords: [String]
        let displayName: String?
        let symbol: String
        let colors: [Color]

        init(_ keywords: [String], _ displayName: String?, _ symbol: String, _ hex: UInt32, _ secondHex: UInt32? = nil) {
            self.keywords = keywords
            self.displayName = displayName
            self.symbol = symbol

            if let secondHex {
                self.colors = [Color(brandHex: hex), Color(brandHex: secondHex)]
            } else {
                self.colors = [Color(brandHex: hex), Color(brandHex: hex).mixedWithBlack(0.18)]
            }
        }

        /// Short keywords have to match a whole word so "gaz" does not fire on
        /// "magazine" and "hat" does not fire on "WhatsApp". Longer ones are
        /// matched against the name with its spaces removed, which lets a single
        /// keyword cover both "Apple Music" and "AppleMusic".
        func matches(_ text: MatchText) -> Bool {
            keywords.contains { keyword in
                if keyword.contains(" ") {
                    return text.joined.contains(keyword)
                }

                if keyword.count <= 4 {
                    return text.words.contains(keyword)
                }

                return text.compact.contains(keyword)
            }
        }
    }

    // MARK: - Known services

    /// Ordered most specific first, so "Apple Music" never matches plain "Apple".
    private static let brands: [Entry] = [
        // Music & audio
        Entry(["applemusic"], "Apple Music", "music.note", 0xFA243C, 0xFF6482),
        Entry(["youtubemusic", "ytmusic"], "YouTube Music", "music.note", 0xFF0033, 0xCC0000),
        Entry(["spotify"], "Spotify", "music.note", 0x1DB954, 0x11893C),
        Entry(["deezer"], "Deezer", "waveform", 0xA238FF, 0x6C1FD4),
        Entry(["tidal"], "Tidal", "waveform", 0x1A1A1A, 0x3A3A3A),
        Entry(["soundcloud"], "SoundCloud", "waveform", 0xFF5500, 0xFF8800),
        Entry(["fizy"], "fizy", "music.note", 0x00C3E3, 0x0090C0),
        Entry(["audible"], "Audible", "headphones", 0xF8991C, 0xD97706),
        Entry(["storytel"], "Storytel", "headphones", 0xE8523F, 0xC03A2B),
        Entry(["podcast"], nil, "headphones", 0x9146FF, 0x6B21D6),

        // Video & TV
        // Distinct glyph from YouTube's, which is also red with a play mark.
        Entry(["netflix"], "Netflix", "film.stack.fill", 0xE50914, 0xB20710),
        Entry(["disney"], "Disney+", "sparkles", 0x113CCF, 0x0A2585),
        Entry(["primevideo", "amazonprime", "prime"], "Amazon Prime", "play.tv.fill", 0x00A8E1, 0x0077A8),
        Entry(["appletv", "apple tv"], "Apple TV+", "appletv.fill", 0x1C1C1E, 0x3A3A3C),
        Entry(["hbomax", "hbo", "maxstream"], "HBO Max", "play.circle.fill", 0x002BE7, 0x5B21B6),
        Entry(["hulu"], "Hulu", "play.rectangle.fill", 0x1CE783, 0x0FA860),
        Entry(["youtube"], "YouTube", "play.rectangle.fill", 0xFF0000, 0xCC0000),
        Entry(["twitch"], "Twitch", "video.fill", 0x9146FF, 0x6441A5),
        Entry(["mubi"], "MUBI", "film.stack.fill", 0x001489, 0x000C4D),
        Entry(["blutv", "blu tv"], "BluTV", "play.tv.fill", 0x00A9E0, 0x0072A3),
        Entry(["exxen"], "Exxen", "play.tv.fill", 0xF2C200, 0xC79A00),
        Entry(["tabii"], "tabii", "play.tv.fill", 0xE30613, 0xA80410),
        Entry(["gain"], "Gain", "play.tv.fill", 0xFF3B30, 0xC02318),
        Entry(["todtv", "tod", "beinconnect", "bein"], "TOD", "play.tv.fill", 0x3A0CA3, 0x24076B),
        Entry(["dsmart", "dsport"], "D-Smart", "tv.fill", 0xE4002B, 0xA80020),
        Entry(["digiturk"], "Digiturk", "tv.fill", 0x00539F, 0x003A70),

        // AI & productivity
        Entry(["chatgpt", "openai"], "ChatGPT", "sparkles", 0x10A37F, 0x0B7A5E),
        Entry(["claude", "anthropic"], "Claude", "sparkles", 0xD97757, 0xB85C3C),
        Entry(["gemini", "googleai"], "Gemini", "sparkles", 0x4285F4, 0x2B6CD4),
        Entry(["midjourney"], "Midjourney", "wand.and.rays", 0x1A1A1A, 0x4A4A4A),
        Entry(["perplexity"], "Perplexity", "brain.head.profile", 0x20808D, 0x145A64),
        Entry(["copilot"], "GitHub Copilot", "chevron.left.forwardslash.chevron.right", 0x24292E, 0x4A5058),
        Entry(["cursor"], "Cursor", "chevron.left.forwardslash.chevron.right", 0x1E1E1E, 0x454545),
        Entry(["notion"], "Notion", "note.text", 0x2F2F2F, 0x5A5A5A),
        Entry(["figma"], "Figma", "paintbrush.pointed.fill", 0xF24E1E, 0xA259FF),
        Entry(["canva"], "Canva", "paintbrush.pointed.fill", 0x00C4CC, 0x7D2AE8),
        Entry(["adobe", "photoshop", "lightroom"], "Adobe", "photo.fill", 0xED1C24, 0xB3151B),
        Entry(["microsoft", "office365", "microsoft365"], "Microsoft 365", "doc.fill", 0xD83B01, 0xA32D01),
        Entry(["jetbrains"], "JetBrains", "chevron.left.forwardslash.chevron.right", 0xFE315D, 0xC01847),
        Entry(["github"], "GitHub", "chevron.left.forwardslash.chevron.right", 0x24292E, 0x4A5058),
        Entry(["slack"], "Slack", "number", 0x4A154B, 0x36C5F0),
        Entry(["zoom"], "Zoom", "video.fill", 0x2D8CFF, 0x0B5CD5),
        Entry(["dropbox"], "Dropbox", "externaldrive.fill", 0x0061FF, 0x0044B5),
        Entry(["googleone", "googledrive", "googlestorage"], "Google One", "cloud.fill", 0x4285F4, 0x34A853),
        Entry(["icloud"], "iCloud+", "icloud.fill", 0x3693F3, 0x1B6FD0),
        Entry(["linkedin"], "LinkedIn", "briefcase.fill", 0x0A66C2, 0x074A8F),
        Entry(["1password", "onepassword", "bitwarden", "lastpass"], nil, "key.fill", 0x0572EC, 0x0347A0),
        Entry(["nordvpn", "expressvpn", "surfshark", "protonvpn"], nil, "lock.shield.fill", 0x4687FF, 0x2A5FD0),

        // Gaming
        Entry(["playstation", "psplus", "ps plus"], "PlayStation Plus", "gamecontroller.fill", 0x0070D1, 0x00458A),
        Entry(["xbox", "gamepass"], "Xbox Game Pass", "gamecontroller.fill", 0x107C10, 0x0A560A),
        Entry(["nintendo", "switchonline"], "Nintendo Switch Online", "gamecontroller.fill", 0xE60012, 0xA8000D),
        Entry(["steam"], "Steam", "gamecontroller.fill", 0x1B2838, 0x2A475E),
        Entry(["applearcade"], "Apple Arcade", "arcade.stick", 0xF94C57, 0xD32836),
        Entry(["epicgames", "eaplay", "ubisoft"], nil, "gamecontroller.fill", 0x2A2A2A, 0x555555),

        // Learning, health, lifestyle
        Entry(["duolingo"], "Duolingo", "character.bubble.fill", 0x58CC02, 0x3D9101),
        Entry(["strava"], "Strava", "figure.run", 0xFC4C02, 0xC03A01),
        Entry(["headspace", "calm"], nil, "moon.stars.fill", 0xF47D31, 0xE0625A),
        Entry(["kindle", "goodreads", "scribd"], nil, "book.fill", 0xF7A600, 0xC08000),
        Entry(["udemy", "coursera", "skillshare", "masterclass"], nil, "graduationcap.fill", 0x5624D0, 0x3A1790),
        Entry(["medium", "substack", "nytimes", "economist"], nil, "newspaper.fill", 0x1A8917, 0x0F5B0F),

        // Turkish services & utilities
        Entry(["turkcell", "superonline"], "Turkcell", "antenna.radiowaves.left.and.right", 0xFFC900, 0xE0A800),
        Entry(["vodafone"], "Vodafone", "antenna.radiowaves.left.and.right", 0xE60000, 0xA80000),
        Entry(["turktelekom", "ttnet"], "Türk Telekom", "wifi", 0x00A0DF, 0x0070A0),
        Entry(["getir"], "Getir", "bicycle", 0x5D3EBC, 0x3F2A87),
        Entry(["yemeksepeti", "trendyolgo", "migros"], nil, "fork.knife", 0xFA0050, 0xC00040),
        Entry(["trendyol"], "Trendyol", "bag.fill", 0xF27A1A, 0xC05E10),
        Entry(["hepsiburada"], "Hepsiburada", "bag.fill", 0xFF6000, 0xC04800),
        Entry(["amazon"], "Amazon", "shippingbox.fill", 0xFF9900, 0x232F3E),
        Entry(["apple"], "Apple", "apple.logo", 0x1C1C1E, 0x48484A),
        Entry(["google"], "Google", "globe", 0x4285F4, 0xEA4335),
    ]

    /// Generic categories, checked after the named brands.
    private static let categories: [Entry] = [
        Entry(["gym", "spor", "fitness", "fit"], nil, "dumbbell.fill", 0xFF3B30, 0xC0281F),
        Entry(["sigorta", "insurance", "policy", "police"], nil, "shield.lefthalf.filled", 0x0A84FF, 0x0059B3),
        Entry(["kira", "rent", "aidat"], nil, "house.fill", 0x8E8E93, 0x636366),
        Entry(["internet", "fiber", "modem"], nil, "wifi", 0x0A84FF, 0x0059B3),
        Entry(["hat", "phone", "telefon", "mobil", "gsm"], nil, "phone.fill", 0x30D158, 0x1F9B41),
        Entry(["elektrik", "electric", "enerji"], nil, "bolt.fill", 0xFFD60A, 0xD4A800),
        Entry(["su", "water", "aski"], nil, "drop.fill", 0x64D2FF, 0x2A9FCC),
        Entry(["dogalgaz", "gas", "gaz"], nil, "flame.fill", 0xFF9F0A, 0xD07800),
        Entry(["araba", "car", "arac", "otopark", "parking"], nil, "car.fill", 0x5E5CE6, 0x3F3DB3),
        Entry(["okul", "kurs", "course", "school", "egitim", "ders"], nil, "graduationcap.fill", 0x5624D0, 0x3A1790),
        Entry(["gazete", "dergi", "news", "magazine"], nil, "newspaper.fill", 0x8E8E93, 0x5A5A5F),
        Entry(["cloud", "storage", "depolama", "backup", "yedek"], nil, "icloud.fill", 0x3693F3, 0x1B6FD0),
        Entry(["vpn", "proxy"], nil, "lock.shield.fill", 0x4687FF, 0x2A5FD0),
        Entry(["oyun", "game", "gaming"], nil, "gamecontroller.fill", 0x9146FF, 0x6441A5),
        Entry(["kitap", "book", "ebook"], nil, "book.fill", 0xAF52DE, 0x7B2FA8),
        Entry(["kahve", "coffee", "cafe"], nil, "cup.and.saucer.fill", 0xA2845E, 0x6F5940),
        Entry(["yemek", "food", "restaurant", "market"], nil, "fork.knife", 0xFF375F, 0xC02244),
        Entry(["saglik", "health", "medical", "doktor", "clinic"], nil, "cross.case.fill", 0xFF453A, 0xC02F27),
        Entry(["muzik", "music", "radio"], nil, "music.note", 0x1DB954, 0x11893C),
        Entry(["film", "dizi", "tv", "stream", "izle"], nil, "play.rectangle.fill", 0xE50914, 0xB20710),
        Entry(["haber", "blog", "newsletter", "bulten"], nil, "envelope.fill", 0x0A84FF, 0x0059B3),
        Entry(["evcil", "pet", "kedi", "kopek"], nil, "pawprint.fill", 0xFF9F0A, 0xD07800),
        Entry(["ulasim", "metro", "otobus", "transit", "kart"], nil, "tram.fill", 0x30B0C7, 0x1E7A8C),
        Entry(["ucak", "flight", "airline", "miles"], nil, "airplane", 0x64D2FF, 0x2A9FCC),
        Entry(["design", "tasarim", "photo", "fotograf"], nil, "camera.fill", 0xBF5AF2, 0x8A34B8),
        Entry(["kod", "code", "developer", "api", "hosting", "server", "domain"], nil, "chevron.left.forwardslash.chevron.right", 0x5E5CE6, 0x3F3DB3),
    ]

    /// Suggestions offered as quick-pick chips on the add screen.
    static let popularNames = [
        "Spotify", "Netflix", "YouTube Premium", "ChatGPT", "iCloud+",
        "Apple Music", "Amazon Prime", "Disney+", "Adobe", "Canva",
        "BluTV", "Exxen", "Duolingo", "GitHub", "Claude",
    ]

    // MARK: - Lookup

    static func mark(for name: String) -> BrandMark {
        let text = MatchText(name)

        // Nothing typed yet: a neutral card rather than a random monogram tile.
        guard !text.compact.isEmpty else {
            return BrandMark(
                symbol: "creditcard.fill",
                monogram: "?",
                colors: [Color(brandHex: 0x9AA0AA), Color(brandHex: 0x6C7280)]
            )
        }

        if let entry = entry(matching: text) {
            return BrandMark(
                symbol: entry.symbol,
                monogram: monogram(for: name),
                colors: entry.colors
            )
        }

        return BrandMark(
            symbol: nil,
            monogram: monogram(for: name),
            colors: fallbackColors(for: text.joined)
        )
    }

    /// Tidies up the spelling of a brand the user typed on its own — "netflix"
    /// becomes "Netflix". Anything with extra words of their own ("Netflix
    /// family plan") is left exactly as written.
    static func displayName(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = MatchText(trimmed)

        guard let match = brands.first(where: { $0.matches(text) }),
              let canonical = match.displayName else {
            return trimmed
        }

        let isBrandNameAlone = text.compact == MatchText(canonical).compact
            || match.keywords.contains(text.compact)

        return isBrandNameAlone ? canonical : trimmed
    }

    // MARK: - Remote icon support

    /// Cache key for a name: "Disney+" and "disney +" share an icon.
    static func iconKey(for name: String) -> String {
        BrandIconService.words(name).joined()
    }

    /// What to search the App Store for: the canonical brand spelling when we
    /// know it ("netflix" → "Netflix"), otherwise exactly what was typed.
    static func iconSearchTerm(for name: String) -> String {
        displayName(for: name)
    }

    /// True for things like "Kira", "Spor Salonu" or "Elektrik" that are not a
    /// brand, so they never trigger a network lookup.
    static func isGenericCategory(_ name: String) -> Bool {
        let text = MatchText(name)
        guard !brands.contains(where: { $0.matches(text) }) else { return false }
        return categories.contains { $0.matches(text) }
    }

    private static func entry(matching text: MatchText) -> Entry? {
        guard !text.joined.isEmpty else { return nil }

        if let brand = brands.first(where: { $0.matches(text) }) {
            return brand
        }

        return categories.first { $0.matches(text) }
    }

    /// A subscription name reduced to a form that is safe to match against:
    /// lowercased, diacritic-folded and stripped of punctuation.
    fileprivate struct MatchText {
        let joined: String
        let compact: String
        let words: [String]

        init(_ text: String) {
            let cleaned = text
                .folding(
                    options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
                    locale: Locale(identifier: "en_US")
                )
                .lowercased()
                .map { $0.isLetter || $0.isNumber ? $0 : " " }

            words = String(cleaned).split(separator: " ").map(String.init)
            joined = words.joined(separator: " ")
            compact = words.joined()
        }
    }

    /// One letter for a single word, initials for multiple words.
    private static func monogram(for name: String) -> String {
        let words = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ")
            .filter { $0.contains(where: { $0.isLetter || $0.isNumber }) }

        guard let first = words.first?.first else { return "?" }

        if words.count > 1, let second = words[1].first {
            return "\(first)\(second)".uppercased()
        }

        return String(first).uppercased()
    }

    /// Stable per-name colour so an unknown subscription always looks the same.
    private static func fallbackColors(for normalized: String) -> [Color] {
        let palette: [(UInt32, UInt32)] = [
            (0x0A84FF, 0x0059B3),
            (0x30D158, 0x1F9B41),
            (0xFF9F0A, 0xD07800),
            (0xBF5AF2, 0x8A34B8),
            (0xFF375F, 0xC02244),
            (0x64D2FF, 0x2A9FCC),
            (0x5E5CE6, 0x3F3DB3),
            (0xFFD60A, 0xD4A800),
        ]

        let hash = normalized.unicodeScalars.reduce(UInt32(7)) { partial, scalar in
            partial &* 31 &+ scalar.value
        }

        let pair = palette[Int(hash % UInt32(palette.count))]

        return [Color(brandHex: pair.0), Color(brandHex: pair.1)]
    }
}

extension Color {
    init(brandHex hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// Darker variant used to build a two-stop gradient from a single brand colour.
    func mixedWithBlack(_ amount: Double) -> Color {
        let components = UIColor(self).cgColor.components ?? [0, 0, 0, 1]
        let factor = 1 - amount

        return Color(
            red: Double(components[0]) * factor,
            green: Double(components.count > 2 ? components[1] : components[0]) * factor,
            blue: Double(components.count > 2 ? components[2] : components[0]) * factor
        )
    }
}
