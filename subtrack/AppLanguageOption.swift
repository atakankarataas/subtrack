import Foundation

enum AppLanguageOption: String, CaseIterable, Identifiable {
    case english = "en"
    case turkish = "tr"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .english: return "English"
        case .turkish: return "Türkçe"
        }
    }

    /// Locale for every number and date the app shows, so the UI language
    /// and the number format always agree ("₺1,188.00" vs "₺1.188,00").
    var locale: Locale {
        Locale(identifier: self == .turkish ? "tr_TR" : "en_US")
    }

    /// The language picked in Settings, for code outside the view tree.
    static var current: AppLanguageOption {
        let rawValue = UserDefaults.standard.string(forKey: "selectedLanguage") ?? AppLanguageOption.english.rawValue
        return AppLanguageOption(rawValue: rawValue) ?? .english
    }

    var icon: String {
        switch self {
        case .english: return "globe"
        case .turkish: return "flag.fill"
        }
    }
}

struct AppText {
    let language: AppLanguageOption

    var loadingRates: String {
        language == .english ? "Loading rates..." : "Kurlar yükleniyor..."
    }

    var cachedRates: String {
        language == .english ? "Cached rates" : "Kayıtlı kurlar"
    }

    var brandIcons: String {
        language == .english ? "Real app icons" : "Gerçek uygulama ikonları"
    }

    var brandIconsDescription: String {
        language == .english
            ? "Looks up service names on the App Store to show their icons"
            : "İkonları göstermek için servis adlarını App Store'da arar"
    }

    var notifications: String {
        language == .english ? "Notifications" : "Bildirimler"
    }

    var notificationsEnabled: String {
        language == .english ? "Reminders are enabled" : "Hatırlatmalar açık"
    }

    var notificationsDisabled: String {
        language == .english ? "Notifications are disabled" : "Bildirimler kapalı"
    }

    var notificationPermissionNotRequested: String {
        language == .english ? "Permission will be requested when you add a reminder" : "Bir hatırlatma eklediğinde izin istenecek"
    }

    var remindersOffTitle: String {
        language == .english ? "Reminders are off" : "Hatırlatmalar kapalı"
    }

    var remindersOffMessage: String {
        language == .english
            ? "Notifications are turned off for Subtrack, so you won't be reminded before payments. You can turn them on in Settings."
            : "Subtrack için bildirimler kapalı, bu yüzden ödemelerden önce hatırlatma almayacaksın. Ayarlar'dan açabilirsin."
    }

    var remindersOffInline: String {
        language == .english
            ? "Notifications are off, so these reminders won't arrive."
            : "Bildirimler kapalı, bu hatırlatmalar gelmeyecek."
    }

    var notNow: String {
        language == .english ? "Not Now" : "Şimdi Değil"
    }

    var openSettings: String {
        language == .english ? "Open Settings" : "Ayarları Aç"
    }

    var enable: String {
        language == .english ? "Enable" : "Etkinleştir"
    }

    var errorTitle: String {
        language == .english ? "Something went wrong" : "Bir sorun oluştu"
    }

    var saveError: String {
        language == .english ? "The subscription couldn't be saved. Please try again." : "Abonelik kaydedilemedi. Lütfen tekrar dene."
    }

    var updateError: String {
        language == .english ? "The changes couldn't be saved. Please try again." : "Değişiklikler kaydedilemedi. Lütfen tekrar dene."
    }

    var deleteError: String {
        language == .english ? "The subscription couldn't be deleted. Please try again." : "Abonelik silinemedi. Lütfen tekrar dene."
    }

    var ok: String {
        language == .english ? "OK" : "Tamam"
    }

    var thisMonth: String {
        // The figure is yearly and weekly plans spread over 12 months, not
        // what is charged in the current calendar month.
        language == .english ? "Monthly Average" : "Aylık Ortalama"
    }

    var active: String {
        language == .english ? "Active" : "Aktif"
    }

    var yearly: String {
        language == .english ? "Yearly" : "Yıllık"
    }

    var searchSubscriptions: String {
        language == .english ? "Search subscriptions" : "Abonelik ara"
    }

    var noSubscriptions: String {
        language == .english ? "No subscriptions yet" : "Henüz abonelik yok"
    }

    var emptyDescription: String {
        language == .english
        ? "Add subscriptions like Spotify, Apple, and ChatGPT to track your monthly spending."
        : "Spotify, Apple, ChatGPT gibi aboneliklerini ekleyip aylık harcamalarını takip etmeye başla."
    }

    var addFirstSubscription: String {
        language == .english ? "Add First Subscription" : "İlk Aboneliği Ekle"
    }

    var add: String {
        language == .english ? "Add" : "Ekle"
    }

    var pricePlaceholder: String {
        language == .english ? "0.00" : "0,00"
    }

    var addSubscription: String {
        language == .english ? "Add Subscription" : "Abonelik Ekle"
    }

    var newSubscription: String {
        language == .english ? "New Subscription" : "Yeni Abonelik"
    }

    var addSubscriptionDescription: String {
        language == .english
        ? "Fill in the details and start tracking."
        : "Bilgileri doldur ve takibe başla."
    }

    var edit: String {
        language == .english ? "Edit" : "Düzenle"
    }

    var done: String {
        language == .english ? "Done" : "Bitti"
    }

    var cancel: String {
        language == .english ? "Cancel" : "İptal"
    }

    var name: String {
        language == .english ? "Name" : "Ad"
    }

    var price: String {
        language == .english ? "Price" : "Fiyat"
    }

    var currency: String {
        language == .english ? "Currency" : "Para Birimi"
    }

    var period: String {
        language == .english ? "Period" : "Periyot"
    }

    var nextPayment: String {
        language == .english ? "Next payment" : "Sonraki ödeme"
    }

    var reminder: String {
        language == .english ? "Reminder" : "Hatırlatma"
    }

    var remindBefore: String {
        language == .english ? "Remind before" : "Önceden hatırlat"
    }

    var save: String {
        language == .english ? "Save" : "Kaydet"
    }

    var searchServices: String {
        language == .english ? "Search or type a name" : "Ara veya bir ad yaz"
    }

    var otherService: String {
        language == .english ? "Other" : "Diğer"
    }

    var back: String {
        language == .english ? "Back" : "Geri"
    }

    var close: String {
        language == .english ? "Close" : "Kapat"
    }

    var editName: String {
        language == .english ? "Edit name" : "Adı düzenle"
    }

    var editPrice: String {
        language == .english ? "Edit price" : "Fiyatı düzenle"
    }

    var discardChangesTitle: String {
        language == .english ? "You have unsaved changes" : "Kaydedilmemiş değişiklikler var"
    }

    var discardChanges: String {
        language == .english ? "Discard Changes" : "Değişikliklerden Vazgeç"
    }

    var keepEditing: String {
        language == .english ? "Keep Editing" : "Düzenlemeye Devam Et"
    }

    var noReminder: String {
        language == .english ? "No reminder" : "Hatırlatma yok"
    }

    func addCustomService(_ name: String) -> String {
        language == .english ? "Add “\(name)”" : "“\(name)” ekle"
    }

    /// "1 day before", "1, 3 days before", "1, 3, 7 gün önce".
    func remindersSummary(_ days: [Int]) -> String {
        guard !days.isEmpty else { return noReminder }
        let list = days.map(String.init).joined(separator: ", ")
        if language == .turkish { return "\(list) gün önce" }
        return days == [1] ? "1 day before" : "\(list) days before"
    }

    var deleteSubscription: String {
        language == .english ? "Delete Subscription" : "Aboneliği Sil"
    }

    var deleteSubscriptionTitle: String {
        language == .english ? "Delete Subscription?" : "Aboneliği Sil?"
    }

    var delete: String {
        language == .english ? "Delete" : "Sil"
    }

    var appearance: String {
        language == .english ? "Appearance" : "Görünüm"
    }

    var languageTitle: String {
        language == .english ? "Language" : "Dil"
    }

    var displayCurrencyTitle: String {
        language == .english ? "Currency" : "Para birimi"
    }

    var settings: String {
        language == .english ? "Settings" : "Ayarlar"
    }

    var calendar: String {
        language == .english ? "Calendar" : "Takvim"
    }

    var monthTotal: String {
        language == .english ? "Due this month" : "Bu ay ödenecek"
    }

    var noPaymentsThisDay: String {
        language == .english ? "Nothing due this day" : "Bu gün ödeme yok"
    }

    var noPaymentsThisMonth: String {
        language == .english ? "Nothing due this month" : "Bu ay ödeme yok"
    }

    var general: String {
        language == .english ? "General" : "Genel"
    }

    var mode: String {
        language == .english ? "Mode" : "Mod"
    }

    var themeTitle: String {
        language == .english ? "Theme" : "Tema"
    }

    var upcoming: String {
        language == .english ? "Upcoming" : "Yaklaşan"
    }

    var noResults: String {
        language == .english ? "No matches" : "Sonuç yok"
    }

    var popular: String {
        language == .english ? "Popular" : "Popüler"
    }

    func upcomingGroup(_ group: UpcomingGroup) -> String {
        switch group {
        case .withinThreeDays:
            return language == .english ? "Next 3 days" : "3 gün içinde"
        case .withinWeek:
            return language == .english ? "This week" : "Bu hafta"
        case .later:
            return language == .english ? "Later" : "Daha sonra"
        }
    }

    func renewsOn(_ date: String) -> String {
        language == .english ? "Renews \(date)" : "\(date) tarihinde yenilenir"
    }

    func noResultsDescription(_ query: String) -> String {
        language == .english
        ? "Nothing matches “\(query)”."
        : "“\(query)” ile eşleşen abonelik yok."
    }

    /// Relative wording for the next payment, used on the subscription cards.
    func daysRemaining(_ days: Int) -> String {
        if days < 0 {
            return language == .english ? "Overdue" : "Geçti"
        }

        if days == 0 {
            return language == .english ? "Today" : "Bugün"
        }

        if days == 1 {
            return language == .english ? "Tomorrow" : "Yarın"
        }

        return language == .english ? "\(days) days left" : "\(days) gün kaldı"
    }

    func deleteSubscriptionMessage(_ name: String) -> String {
        language == .english
        ? "\(name) will be permanently deleted."
        : "\(name) aboneliği kalıcı olarak silinecek."
    }

    func daysBefore(_ day: Int) -> String {
        if language == .turkish {
            return "\(day) gün"
        }

        return day == 1 ? "1 day" : "\(day) days"
    }

    func billingCycle(_ cycle: BillingCycle) -> String {
        switch cycle {
        case .weekly:
            return language == .english ? "Weekly" : "Haftalık"
        case .monthly:
            return language == .english ? "Monthly" : "Aylık"
        case .yearly:
            return language == .english ? "Yearly" : "Yıllık"
        }
    }
}
