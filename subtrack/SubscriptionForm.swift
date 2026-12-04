import SwiftUI

/// Building blocks shared by the add and edit sheets, so both look and behave
/// the same and a change to one is a change to both.
enum SubscriptionFormField {
    case name
    case price
}

/// Icon, name and price edited in place at the top of the sheet.
struct SubscriptionFormHeader: View {
    @Binding var name: String
    @Binding var priceText: String
    @Binding var currency: String
    var focus: FocusState<SubscriptionFormField?>.Binding
    let theme: AppThemeOption
    let t: AppText
    var subtitle: String?

    var body: some View {
        VStack(spacing: 10) {
            BrandMarkView(name: name, size: 60)
                .animation(.easeInOut(duration: 0.25), value: name)

            TextField(t.name, text: $name)
                .font(.system(size: 21, weight: .semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(theme.primaryText)
                .focused(focus, equals: .name)
                .submitLabel(.next)
                .onSubmit { focus.wrappedValue = .price }

            HStack(spacing: 6) {
                Menu {
                    ForEach(DisplayCurrencyOption.allCases) { option in
                        Button(option.label) {
                            HapticManager.selection()
                            currency = option.rawValue
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(CurrencyHelper.symbol(for: currency))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.secondaryText)
                }

                TextField(t.pricePlaceholder, text: $priceText)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 36, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(theme.primaryText)
                    .focused(focus, equals: .price)
                    .fixedSize()
            }

            if let subtitle {
                Text(subtitle)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }
}

/// One size scale for every sheet control, so nothing looks oversized next
/// to its neighbour: 15 pt labels, 36 pt controls, 16 pt card corners.
enum FormMetrics {
    static let labelFont = Font.subheadline
    static let controlFont = Font.subheadline.weight(.medium)
    static let controlHeight: CGFloat = 36
    static let cardRadius: CGFloat = 16
    static let cardPadding: CGFloat = 16
}

/// Sheet top bar: small text actions either side, a centered title. Replaces
/// the system bar, whose glass buttons dwarfed the title.
struct SheetHeaderBar: View {
    let title: String
    let theme: AppThemeOption
    let cancelTitle: String
    let onCancel: () -> Void
    var confirmTitle: String?
    var confirmDisabled = false
    var onConfirm: (() -> Void)?

    var body: some View {
        ZStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(theme.primaryText)
                .lineLimit(1)
                .padding(.horizontal, 80)

            HStack {
                Button(cancelTitle, action: onCancel)
                    .font(.body)
                    .foregroundStyle(theme.secondaryText)

                Spacer()

                if let confirmTitle, let onConfirm {
                    Button(confirmTitle, action: onConfirm)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(confirmDisabled ? theme.secondaryText.opacity(0.5) : theme.accent)
                        .disabled(confirmDisabled)
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .frame(height: 52)
        .background(theme.background)
    }
}

/// Equal-width pills used for both the billing period (one choice) and the
/// reminders (any number), so the two cards read as one form.
struct FormSegments<Value: Hashable>: View {
    let options: [Value]
    let isSelected: (Value) -> Bool
    let title: (Value) -> String
    let theme: AppThemeOption
    let onTap: (Value) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options, id: \.self) { option in
                let selected = isSelected(option)
                Button {
                    HapticManager.selection()
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                        onTap(option)
                    }
                } label: {
                    Text(title(option))
                        .font(FormMetrics.controlFont)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(selected ? theme.onAccent : theme.primaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: FormMetrics.controlHeight)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(selected ? theme.accent : theme.subtleFill)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle(pressedScale: 0.96))
            }
        }
    }
}

/// Billing period and next payment date.
struct SubscriptionScheduleCard: View {
    @Binding var billingCycle: BillingCycle
    @Binding var nextPaymentDate: Date
    let theme: AppThemeOption
    let t: AppText

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text(t.period)
                    .font(FormMetrics.labelFont)
                    .foregroundStyle(theme.secondaryText)

                FormSegments(
                    options: BillingCycle.allCases,
                    isSelected: { $0 == billingCycle },
                    title: { t.billingCycle($0) },
                    theme: theme,
                    onTap: { billingCycle = $0 }
                )
            }
            .padding(FormMetrics.cardPadding)

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 0.5)
                .padding(.leading, FormMetrics.cardPadding)

            HStack {
                Text(t.nextPayment)
                    .font(FormMetrics.labelFont)
                    .foregroundStyle(theme.secondaryText)

                Spacer()

                DatePicker(
                    t.nextPayment,
                    selection: $nextPaymentDate,
                    in: Calendar.current.startOfDay(for: Date())...,
                    displayedComponents: .date
                )
                .labelsHidden()
                .tint(theme.accent)
            }
            .padding(.horizontal, FormMetrics.cardPadding)
            .padding(.vertical, 10)
        }
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: FormMetrics.cardRadius, style: .continuous))
    }
}

/// The 1 / 3 / 7 days-before reminders.
struct SubscriptionReminderCard: View {
    @Binding var notificationDays: Set<Int>
    let theme: AppThemeOption
    let t: AppText
    let language: AppLanguageOption

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t.reminder)
                .font(FormMetrics.labelFont)
                .foregroundStyle(theme.secondaryText)

            FormSegments(
                options: [1, 3, 7],
                isSelected: { notificationDays.contains($0) },
                title: { t.daysBefore($0) },
                theme: theme,
                onTap: { day in
                    if notificationDays.contains(day) {
                        notificationDays.remove(day)
                    } else {
                        notificationDays.insert(day)
                    }
                }
            )

            if !notificationDays.isEmpty {
                ReminderPermissionNote(language: language, theme: theme)
            }
        }
        .padding(FormMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: FormMetrics.cardRadius, style: .continuous))
    }
}
