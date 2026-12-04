import SwiftUI
import SwiftData
import UIKit

struct SettingsView: View {
    @Query private var subscriptions: [Subscription]
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("selectedTheme") private var selectedTheme = AppThemeOption.mint.rawValue
    @AppStorage("selectedAppearance") private var selectedAppearance = AppAppearanceOption.system.rawValue
    @AppStorage("selectedLanguage") private var selectedLanguage = AppLanguageOption.english.rawValue
    @AppStorage("selectedDisplayCurrency") private var selectedDisplayCurrency = DisplayCurrencyOption.tryCurrency.rawValue

    @State private var currentTheme = AppThemeOption.mint
    @State private var currentAppearance = AppAppearanceOption.system
    @State private var currentLanguage = AppLanguageOption.english
    @State private var currentDisplayCurrency = DisplayCurrencyOption.tryCurrency
    @State private var notificationState = NotificationAuthorizationState.notDetermined
    @AppStorage(BrandIconService.enabledDefaultsKey) private var fetchesBrandIcons = true

    private var theme: AppThemeOption {
        currentTheme
    }

    private var language: AppLanguageOption {
        currentLanguage
    }

    private var t: AppText {
        AppText(language: language)
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 96), spacing: 10)]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 8) {
                        sectionTitle(t.themeTitle)

                        LazyVGrid(columns: gridColumns, spacing: 10) {
                            ForEach(AppThemeOption.allCases) { option in
                                themeTile(
                                    option: option,
                                    isSelected: currentTheme == option
                                ) {
                                    HapticManager.selection()
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                        currentTheme = option
                                        selectedTheme = option.rawValue
                                    }
                                }
                            }
                        }
                    }

                    VStack(spacing: 8) {
                        sectionTitle(t.appearance)

                        LazyVGrid(columns: gridColumns, spacing: 10) {
                            ForEach(AppAppearanceOption.allCases) { option in
                                settingsTile(
                                    title: option.title(language: language),
                                    icon: option.icon,
                                    isSelected: currentAppearance == option
                                ) {
                                    HapticManager.selection()
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                        currentAppearance = option
                                        selectedAppearance = option.rawValue
                                    }
                                }
                            }
                        }
                    }

                    VStack(spacing: 8) {
                        sectionTitle(t.displayCurrencyTitle)

                        LazyVGrid(columns: gridColumns, spacing: 10) {
                            ForEach(DisplayCurrencyOption.allCases) { option in
                                settingsTile(
                                    title: option.label,
                                    icon: "coloncurrencysign.circle.fill",
                                    isSelected: currentDisplayCurrency == option
                                ) {
                                    HapticManager.selection()
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                        currentDisplayCurrency = option
                                        selectedDisplayCurrency = option.rawValue
                                    }

                                    NotificationManager.rescheduleNotifications(for: subscriptions)
                                }
                            }
                        }
                    }

                    notificationStatusCard

                    brandIconsCard

                    VStack(spacing: 8) {
                        sectionTitle(t.languageTitle)

                        LazyVGrid(columns: gridColumns, spacing: 10) {
                            ForEach(AppLanguageOption.allCases) { option in
                                settingsTile(
                                    title: option.title,
                                    icon: option.icon,
                                    isSelected: currentLanguage == option
                                ) {
                                    HapticManager.selection()
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                        currentLanguage = option
                                        selectedLanguage = option.rawValue
                                    }

                                    NotificationManager.rescheduleNotifications(for: subscriptions)
                                }
                            }
                        }
                    }

                    footer
                }
                .padding(20)
            }
            .background(theme.background)
            .navigationTitle(t.settings)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                currentTheme = AppThemeOption(rawValue: selectedTheme) ?? .mint
                currentAppearance = AppAppearanceOption(rawValue: selectedAppearance) ?? .system
                currentLanguage = AppLanguageOption(rawValue: selectedLanguage) ?? .english
                currentDisplayCurrency = DisplayCurrencyOption(rawValue: selectedDisplayCurrency) ?? .tryCurrency
            }
            .task {
                await refreshNotificationState()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task {
                        await refreshNotificationState()
                    }
                }
            }
        }
    }

    private var notificationStatusCard: some View {
        HStack(spacing: 12) {
            Image(systemName: notificationState == .enabled ? "bell.badge.fill" : "bell.slash.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(notificationState == .enabled ? theme.accent : theme.secondaryText)
                .frame(width: 38, height: 38)
                .background(theme.subtleFill)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(t.notifications)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.primaryText)

                Text(notificationStatusText)
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            if notificationState != .enabled {
                Button(notificationState == .disabled ? t.openSettings : t.enable) {
                    HapticManager.selection()

                    if notificationState == .disabled,
                       let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    } else {
                        Task {
                            _ = await NotificationManager.requestPermissionIfNeeded(remindersRequested: true)
                            await refreshNotificationState()
                            NotificationManager.rescheduleNotifications(for: subscriptions)
                        }
                    }
                }
                .font(.caption)
                .fontWeight(.semibold)
                .buttonStyle(.bordered)
                .tint(theme.accent)
            }
        }
        .padding(14)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: theme.shadow, radius: 6, y: 3)
    }

    private var brandIconsCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "app.badge.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(fetchesBrandIcons ? theme.accent : theme.secondaryText)
                .frame(width: 38, height: 38)
                .background(theme.subtleFill)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(t.brandIcons)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.primaryText)

                Text(t.brandIconsDescription)
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Toggle("", isOn: $fetchesBrandIcons)
                .labelsHidden()
                .tint(theme.accent)
                .onChange(of: fetchesBrandIcons) { _, isOn in
                    HapticManager.selection()
                    if !isOn {
                        Task { await BrandIconService.shared.clearCache() }
                    }
                }
        }
        .padding(14)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: theme.shadow, radius: 6, y: 3)
    }

    private var notificationStatusText: String {
        switch notificationState {
        case .enabled:
            return t.notificationsEnabled
        case .disabled:
            return t.notificationsDisabled
        case .notDetermined:
            return t.notificationPermissionNotRequested
        }
    }

    private func refreshNotificationState() async {
        notificationState = await NotificationManager.authorizationState()

        if notificationState == .enabled {
            NotificationManager.rescheduleNotifications(for: subscriptions)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.caption2)
            .fontWeight(.bold)
            .tracking(0.8)
            .foregroundStyle(theme.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    private var footer: some View {
        Text("Subtrack \(appVersion)")
            .font(.caption2)
            .foregroundStyle(theme.secondaryText)
            .padding(.top, 6)
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"

        return "\(version) (\(build))"
    }

    /// Theme tiles preview the actual gradient instead of a flat colour dot.
    private func themeTile(
        option: AppThemeOption,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
        } label: {
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(option.summaryGradient)
                    .frame(width: 38, height: 38)
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                    }

                Text(option.title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(isSelected ? .white : theme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background {
                if isSelected {
                    theme.summaryGradient
                } else {
                    theme.card
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(alignment: .topTrailing) {
                selectionBadge(isSelected)
                    .padding(8)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? .white.opacity(0.28) : .clear, lineWidth: 1)
            }
            .shadow(color: theme.shadow, radius: 6, y: 3)
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.96))
    }

    private func settingsTile(
        title: String,
        icon: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : theme.primaryText)
                    .frame(width: 38, height: 38)
                    .background(isSelected ? .white.opacity(0.16) : theme.subtleFill)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(isSelected ? .white : theme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background {
                if isSelected {
                    theme.summaryGradient
                } else {
                    theme.card
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(alignment: .topTrailing) {
                selectionBadge(isSelected)
                    .padding(8)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? .white.opacity(0.28) : .clear, lineWidth: 1)
            }
            .shadow(color: theme.shadow, radius: 6, y: 3)
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.96))
    }

    @ViewBuilder
    private func selectionBadge(_ isSelected: Bool) -> some View {
        if isSelected {
            Image(systemName: "checkmark")
                .font(.system(size: 9, weight: .black))
                .foregroundStyle(theme.summary)
                .frame(width: 18, height: 18)
                .background(.white)
                .clipShape(Circle())
                .transition(.scale(scale: 0.65).combined(with: .opacity))
        }
    }
}
