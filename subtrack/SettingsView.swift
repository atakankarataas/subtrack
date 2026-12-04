import SwiftUI
import SwiftData
import UIKit

/// Pushed from the home screen. Grouped rows, one control per row, so every
/// setting fits on a single screen without scrolling through big tiles.
struct SettingsView: View {
    @Query private var subscriptions: [Subscription]
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("selectedTheme") private var selectedTheme = AppThemeOption.mint.rawValue
    @AppStorage("selectedAppearance") private var selectedAppearance = AppAppearanceOption.system.rawValue
    @AppStorage("selectedLanguage") private var selectedLanguage = AppLanguageOption.english.rawValue
    @AppStorage("selectedDisplayCurrency") private var selectedDisplayCurrency = DisplayCurrencyOption.tryCurrency.rawValue
    @AppStorage(BrandIconService.enabledDefaultsKey) private var fetchesBrandIcons = true

    @State private var notificationState = NotificationAuthorizationState.notDetermined

    private var theme: AppThemeOption {
        AppThemeOption(rawValue: selectedTheme) ?? .mint
    }

    private var language: AppLanguageOption {
        AppLanguageOption(rawValue: selectedLanguage) ?? .english
    }

    private var t: AppText {
        AppText(language: language)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                section(t.appearance) {
                    row(t.themeTitle, icon: "paintpalette.fill") {
                        themePicker
                    }
                    divider
                    row(t.mode, icon: "circle.lefthalf.filled") {
                        Picker(t.mode, selection: appearanceBinding) {
                            ForEach(AppAppearanceOption.allCases) { option in
                                Image(systemName: option.icon)
                                    .accessibilityLabel(option.title(language: language))
                                    .tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 156)
                    }
                }

                section(t.general) {
                    row(t.displayCurrencyTitle, icon: "banknote.fill") {
                        Picker(t.displayCurrencyTitle, selection: currencyBinding) {
                            ForEach(DisplayCurrencyOption.allCases) { option in
                                Text(option.symbol).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 184)
                    }
                    divider
                    row(t.languageTitle, icon: "globe") {
                        Menu {
                            Picker(t.languageTitle, selection: languageBinding) {
                                ForEach(AppLanguageOption.allCases) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(language.title)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption2.weight(.semibold))
                            }
                            .font(.body)
                            .foregroundStyle(theme.secondaryText)
                        }
                    }
                }

                section(t.notifications) {
                    row(notificationStatusText, icon: "bell.fill", isSecondaryTitle: true) {
                        if notificationState != .enabled {
                            Button(notificationState == .disabled ? t.openSettings : t.enable) {
                                handleNotificationAction()
                            }
                            .font(.body.weight(.semibold))
                            .foregroundStyle(theme.accent)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(theme.accent)
                        }
                    }
                    divider
                    row(t.brandIcons, icon: "app.badge.fill") {
                        Toggle("", isOn: $fetchesBrandIcons)
                            .labelsHidden()
                            .tint(theme.accent)
                    }
                }

                Text("Subtrack \(appVersion)")
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryText)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(theme.background)
        .navigationTitle(t.settings)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: fetchesBrandIcons) { _, isOn in
            HapticManager.selection()
            if !isOn {
                Task { await BrandIconService.shared.clearCache() }
            }
        }
        .task {
            await refreshNotificationState()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await refreshNotificationState() }
            }
        }
    }

    // MARK: - Theme

    private var themePicker: some View {
        HStack(spacing: 6) {
            ForEach(AppThemeOption.allCases) { option in
                let isSelected = option == theme
                Button {
                    HapticManager.selection()
                    withAnimation(.easeOut(duration: 0.2)) {
                        selectedTheme = option.rawValue
                    }
                } label: {
                    Circle()
                        .fill(option.accent)
                        .frame(width: 24, height: 24)
                        .padding(3)
                        .overlay {
                            Circle()
                                .strokeBorder(isSelected ? theme.primaryText : .clear, lineWidth: 1.5)
                        }
                }
                .buttonStyle(PressableButtonStyle(pressedScale: 0.88))
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    // MARK: - Bindings

    private var appearanceBinding: Binding<AppAppearanceOption> {
        Binding(
            get: { AppAppearanceOption(rawValue: selectedAppearance) ?? .system },
            set: {
                HapticManager.selection()
                selectedAppearance = $0.rawValue
            }
        )
    }

    private var currencyBinding: Binding<DisplayCurrencyOption> {
        Binding(
            get: { DisplayCurrencyOption(rawValue: selectedDisplayCurrency) ?? .tryCurrency },
            set: {
                HapticManager.selection()
                selectedDisplayCurrency = $0.rawValue
                NotificationManager.rescheduleNotifications(for: subscriptions)
            }
        )
    }

    private var languageBinding: Binding<AppLanguageOption> {
        Binding(
            get: { language },
            set: {
                HapticManager.selection()
                selectedLanguage = $0.rawValue
                NotificationManager.rescheduleNotifications(for: subscriptions)
            }
        )
    }

    // MARK: - Layout

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.secondaryText)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                content()
            }
            .background(theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func row<Trailing: View>(
        _ title: String,
        icon: String,
        isSecondaryTitle: Bool = false,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.onAccent)
                .frame(width: 30, height: 30)
                .background(theme.accent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text(title)
                .font(.body)
                .foregroundStyle(isSecondaryTitle ? theme.secondaryText : theme.primaryText)
                .lineLimit(2)

            Spacer(minLength: 8)

            trailing()
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 58)
    }

    private var divider: some View {
        Rectangle()
            .fill(theme.hairline)
            .frame(height: 0.5)
            .padding(.leading, 56)
    }

    // MARK: - Notifications

    private var notificationStatusText: String {
        switch notificationState {
        case .enabled: return t.notificationsEnabled
        case .disabled: return t.notificationsDisabled
        case .notDetermined: return t.notificationPermissionNotRequested
        }
    }

    private func handleNotificationAction() {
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

    private func refreshNotificationState() async {
        notificationState = await NotificationManager.authorizationState()

        if notificationState == .enabled {
            NotificationManager.rescheduleNotifications(for: subscriptions)
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
