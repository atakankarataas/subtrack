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
    /// Small pencils beside name and price. The edit sheet shows existing
    /// values that otherwise read as plain text, not as fields.
    var showsEditHints = false

    var body: some View {
        VStack(spacing: 10) {
            BrandMarkView(name: name, size: 60)
                .animation(.easeInOut(duration: 0.25), value: name)

            if showsEditHints {
                // Same-width spacer on the left keeps the name centered.
                HStack(spacing: 6) {
                    editHint(for: .name).hidden()
                    nameField.fixedSize()
                    editHint(for: .name)
                }
                .frame(maxWidth: .infinity)
            } else {
                nameField
            }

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

                if showsEditHints {
                    editHint(for: .price)
                }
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

    private var nameField: some View {
        TextField(t.name, text: $name)
            .font(.system(size: 21, weight: .semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(theme.primaryText)
            .focused(focus, equals: .name)
            .submitLabel(.next)
            .onSubmit { focus.wrappedValue = .price }
    }

    /// Tapping it focuses the field; it fades while that field is being edited.
    private func editHint(for field: SubscriptionFormField) -> some View {
        Button {
            focus.wrappedValue = field
        } label: {
            Image(systemName: "pencil")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.secondaryText)
                .frame(width: 26, height: 26)
                .background(Circle().fill(theme.subtleFill))
        }
        .buttonStyle(.plain)
        .opacity(focus.wrappedValue == field ? 0 : 1)
        .animation(.easeOut(duration: 0.15), value: focus.wrappedValue)
    }
}

/// One size scale for every sheet control, so nothing looks oversized next
/// to its neighbour: 15 pt labels, 32 pt controls, 52 pt rows.
enum FormMetrics {
    static let labelFont = Font.subheadline
    static let controlFont = Font.subheadline.weight(.medium)
    static let controlHeight: CGFloat = 32
    static let rowHeight: CGFloat = 54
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
    /// Draws the leading action as "‹ Back" instead of plain text.
    var showsBackChevron = false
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
                Button(action: onCancel) {
                    HStack(spacing: 3) {
                        if showsBackChevron {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        Text(cancelTitle)
                    }
                }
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

/// Small pills used for both the billing period (one choice) and the
/// reminders (any number). Selection is a soft tint, never a solid fill:
/// solid accent is kept for the sheet's main action alone.
struct FormSegments<Value: Hashable>: View {
    let options: [Value]
    let isSelected: (Value) -> Bool
    let title: (Value) -> String
    let theme: AppThemeOption
    let segmentWidth: CGFloat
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
                        .font(selected ? FormMetrics.controlFont.weight(.semibold) : FormMetrics.controlFont)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(selected ? theme.primaryText : theme.secondaryText)
                        .frame(width: segmentWidth, height: FormMetrics.controlHeight)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(selected ? theme.accent.opacity(0.2) : theme.subtleFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(theme.accent.opacity(selected ? 0.55 : 0), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle(pressedScale: 0.95))
            }
        }
    }
}

/// Period, next payment and reminders as three rows of one card: label on
/// the left, control on the right.
struct SubscriptionOptionsCard: View {
    @Binding var billingCycle: BillingCycle
    @Binding var nextPaymentDate: Date
    @Binding var notificationDays: Set<Int>
    let theme: AppThemeOption
    let t: AppText

    @State private var isPickingDate = false

    var body: some View {
        VStack(spacing: 0) {
            row(t.period) {
                FormSegments(
                    options: BillingCycle.allCases,
                    isSelected: { $0 == billingCycle },
                    title: { t.billingCycle($0) },
                    theme: theme,
                    segmentWidth: 70,
                    onTap: { billingCycle = $0 }
                )
            }

            divider

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) {
                    isPickingDate.toggle()
                }
            } label: {
                row(t.nextPayment) {
                    HStack(spacing: 6) {
                        Text(nextPaymentDate.formatted(
                            .dateTime.day().month(.wide).year().locale(t.language.locale)
                        ))
                        .font(FormMetrics.controlFont)
                        .foregroundStyle(isPickingDate ? theme.accent : theme.primaryText)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.secondaryText)
                            .rotationEffect(.degrees(isPickingDate ? 90 : 0))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isPickingDate {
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
                .padding(.horizontal, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            divider

            row(t.remindBefore) {
                FormSegments(
                    options: [1, 3, 7],
                    isSelected: { notificationDays.contains($0) },
                    title: { t.daysBefore($0) },
                    theme: theme,
                    segmentWidth: 58,
                    onTap: { day in
                        if notificationDays.contains(day) {
                            notificationDays.remove(day)
                        } else {
                            notificationDays.insert(day)
                        }
                    }
                )
            }

            if !notificationDays.isEmpty {
                ReminderPermissionNote(language: t.language, theme: theme)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, FormMetrics.cardPadding)
                    .padding(.bottom, 12)
            }
        }
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: FormMetrics.cardRadius, style: .continuous))
        .onChange(of: nextPaymentDate) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) {
                isPickingDate = false
            }
        }
    }

    private func row<Trailing: View>(_ title: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(FormMetrics.labelFont)
                .foregroundStyle(theme.secondaryText)
                .lineLimit(1)

            Spacer(minLength: 0)

            trailing()
        }
        .padding(.horizontal, FormMetrics.cardPadding)
        .frame(minHeight: FormMetrics.rowHeight)
    }

    private var divider: some View {
        Rectangle()
            .fill(theme.hairline)
            .frame(height: 0.5)
            .padding(.leading, FormMetrics.cardPadding)
    }
}
