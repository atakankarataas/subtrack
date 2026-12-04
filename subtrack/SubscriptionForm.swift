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

/// Billing period and next payment date.
struct SubscriptionScheduleCard: View {
    @Binding var billingCycle: BillingCycle
    @Binding var nextPaymentDate: Date
    let theme: AppThemeOption
    let t: AppText

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(t.period)
                    .foregroundStyle(theme.secondaryText)

                Spacer()

                Picker(t.period, selection: $billingCycle) {
                    ForEach(BillingCycle.allCases, id: \.self) { cycle in
                        Text(t.billingCycle(cycle)).tag(cycle)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 222)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 58)

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 0.5)
                .padding(.leading, 16)

            DatePicker(
                t.nextPayment,
                selection: $nextPaymentDate,
                in: Calendar.current.startOfDay(for: Date())...,
                displayedComponents: .date
            )
            .foregroundStyle(theme.secondaryText)
            .padding(.horizontal, 16)
            .frame(minHeight: 58)
        }
        .font(.body)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// The 1 / 3 / 7 days-before reminder chips.
struct SubscriptionReminderCard: View {
    @Binding var notificationDays: Set<Int>
    let theme: AppThemeOption
    let t: AppText
    let language: AppLanguageOption

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(t.reminder)
                .font(.body)
                .foregroundStyle(theme.secondaryText)

            HStack(spacing: 8) {
                chip(day: 1)
                chip(day: 3)
                chip(day: 7)
            }

            if !notificationDays.isEmpty {
                ReminderPermissionNote(language: language, theme: theme)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func chip(day: Int) -> some View {
        let isSelected = notificationDays.contains(day)

        return Button {
            HapticManager.selection()
            withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                if isSelected {
                    notificationDays.remove(day)
                } else {
                    notificationDays.insert(day)
                }
            }
        } label: {
            HStack(spacing: 5) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                }
                Text(t.daysBefore(day))
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(isSelected ? theme.onAccent : theme.primaryText)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(Capsule().fill(isSelected ? theme.accent : theme.subtleFill))
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.94))
    }
}
