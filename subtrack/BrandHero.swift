import SwiftUI

// Shared chrome of the add and edit sheets.

extension View {
    /// Wraps the icon, name and price in a card with a soft wash of the
    /// theme colour, so the sheet follows the theme like the rest of the app.
    func formHero(theme: AppThemeOption) -> some View {
        modifier(FormHeroBackground(theme: theme))
    }
}

private struct FormHeroBackground: ViewModifier {
    let theme: AppThemeOption

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)

        content
            .padding(.vertical, 22)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .background {
                shape
                    .fill(theme.card)
                    .overlay {
                        shape.fill(
                            LinearGradient(
                                colors: [theme.accent.opacity(0.20), theme.accent.opacity(0.04)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                    .overlay {
                        shape.strokeBorder(theme.accent.opacity(0.18), lineWidth: 1)
                    }
            }
    }
}

/// Sheet top bar: round icon buttons (back on the left when there is a step
/// to go back to, close on the right) around a small title. Text buttons
/// like Cancel / Done looked heavier than the title they framed.
struct SheetTopBar: View {
    var title: String?
    let theme: AppThemeOption
    var onBack: (() -> Void)?
    let onClose: () -> Void

    var body: some View {
        ZStack {
            if let title {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)
                    .padding(.horizontal, 60)
            }

            HStack {
                if let onBack {
                    circleButton("chevron.left", action: onBack)
                }

                Spacer()

                circleButton("xmark", action: onClose)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
    }

    private func circleButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(theme.secondaryText)
                .frame(width: 32, height: 32)
                .background(Circle().fill(theme.subtleFill))
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.9))
    }
}

/// The one solid, theme-coloured button of a sheet: Add or Save.
struct SheetPrimaryButton: View {
    let title: String
    let theme: AppThemeOption
    var isLoading = false
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        let inactive = isDisabled && !isLoading

        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView()
                        .tint(theme.onAccent)
                } else {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(inactive ? theme.subtleFill : theme.accent)
            .foregroundStyle(inactive ? theme.secondaryText : theme.onAccent)
            .clipShape(Capsule())
        }
        .disabled(isDisabled || isLoading)
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(theme.background)
    }
}

/// Period, next payment and reminders as one row of small menu chips under
/// the amount: the defaults are right for most people, so they stay out of
/// the way until tapped.
struct SubscriptionOptionChips: View {
    @Binding var billingCycle: BillingCycle
    @Binding var nextPaymentDate: Date
    @Binding var notificationDays: Set<Int>
    let theme: AppThemeOption
    let t: AppText

    @State private var isPickingDate = false

    var body: some View {
        HStack(spacing: 8) {
            Menu {
                Picker(t.period, selection: $billingCycle) {
                    ForEach(BillingCycle.allCases, id: \.self) { cycle in
                        Text(t.billingCycle(cycle)).tag(cycle)
                    }
                }
            } label: {
                chip(icon: "repeat", text: t.billingCycle(billingCycle))
            }

            Button {
                isPickingDate = true
            } label: {
                chip(
                    icon: "calendar",
                    text: nextPaymentDate.formatted(.dateTime.day().month(.abbreviated).locale(t.language.locale))
                )
            }

            Menu {
                ForEach([1, 3, 7], id: \.self) { day in
                    Toggle(t.daysBefore(day), isOn: Binding(
                        get: { notificationDays.contains(day) },
                        set: { isOn in
                            if isOn {
                                notificationDays.insert(day)
                            } else {
                                notificationDays.remove(day)
                            }
                        }
                    ))
                }
            } label: {
                chip(
                    icon: notificationDays.isEmpty ? "bell.slash" : "bell",
                    text: t.remindersSummary(notificationDays.sorted())
                )
            }
            .menuActionDismissBehavior(.disabled)
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.95))
        .sheet(isPresented: $isPickingDate) {
            datePickerSheet
        }
    }

    private func chip(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.secondaryText)

            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.primaryText)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(Capsule().fill(theme.subtleFill))
        .contentShape(Capsule())
    }

    private var datePickerSheet: some View {
        VStack(spacing: 0) {
            Text(t.nextPayment)
                .font(.headline)
                .foregroundStyle(theme.primaryText)
                .padding(.top, 20)

            DatePicker(
                t.nextPayment,
                selection: $nextPaymentDate,
                in: Calendar.current.startOfDay(for: Date())...,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(theme.accent)
            .environment(\.locale, t.language.locale)
            .padding(.horizontal, 16)
        }
        .presentationDetents([.height(440)])
        .presentationDragIndicator(.visible)
        .presentationBackground(theme.background)
        .onChange(of: nextPaymentDate) {
            isPickingDate = false
        }
    }
}
