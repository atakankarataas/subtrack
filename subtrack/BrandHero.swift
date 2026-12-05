import SwiftUI

// Shared chrome of the add and edit sheets.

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
                    .minimumScaleFactor(0.8)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .padding(.horizontal, 60)
            }

            HStack {
                if let onBack {
                    circleButton("chevron.left", label: t.back, action: onBack)
                }

                Spacer()

                circleButton("xmark", label: t.close, action: onClose)
            }
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 50)
        // Room under the drag indicator, so the close button doesn't sit
        // against the sheet's top edge.
        .padding(.top, 10)
    }

    private var t: AppText {
        AppText(language: .current)
    }

    private func circleButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(theme.secondaryText)
                .frame(width: 32, height: 32)
                .background(Circle().fill(theme.subtleFill))
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.9))
        .accessibilityLabel(label)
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
        // One row when it fits; stacked at large text sizes instead of
        // running off the screen.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { chips }
            VStack(spacing: 8) { chips }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .buttonStyle(PressableButtonStyle(pressedScale: 0.95))
        .sheet(isPresented: $isPickingDate) {
            datePickerSheet
        }
    }

    @ViewBuilder
    private var chips: some View {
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
        .padding(.vertical, 6)
        .frame(minHeight: 34)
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

/// Half height on most iPhones, but tall enough on small screens (iPhone SE)
/// for the add/edit form to show its chips and buttons without scrolling.
struct FormSheetDetent: CustomPresentationDetent {
    static func height(in context: Context) -> CGFloat? {
        let half = context.maxDetentValue * 0.5
        return half >= 400 ? half : min(context.maxDetentValue, 480)
    }
}

extension PresentationDetent {
    static let form = Self.custom(FormSheetDetent.self)
}
