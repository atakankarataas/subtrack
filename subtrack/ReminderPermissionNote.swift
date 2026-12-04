import SwiftUI
import UIKit

/// Shown under the reminder chips when notifications are turned off in iOS
/// Settings, so picking reminders never silently does nothing.
struct ReminderPermissionNote: View {
    let language: AppLanguageOption
    let theme: AppThemeOption

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var state = NotificationAuthorizationState.notDetermined

    private var t: AppText { AppText(language: language) }

    var body: some View {
        Group {
            if state == .disabled {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "bell.slash.fill")
                        .foregroundStyle(.orange)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.remindersOffInline)
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)

                        Button(t.openSettings) {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .tint(theme.accent)
                    }
                }
                .transition(.opacity)
            }
        }
        .task(id: scenePhase) {
            state = await NotificationManager.authorizationState()
        }
    }
}
