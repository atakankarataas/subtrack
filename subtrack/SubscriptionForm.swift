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
        // No card around it: a small icon-and-name line, then the price as
        // the one big thing on the screen, since that is what gets typed.
        VStack(spacing: 8) {
            icon
                .padding(.bottom, 2)

            HStack(spacing: 8) {
                nameField
                    .fixedSize()
                    .frame(minWidth: 60)

                if showsEditHints {
                    editHint(for: .name)
                }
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
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.secondaryText)
                }

                // A fixed-size TextField is as wide as its placeholder even
                // when the value is shorter ("87" vs "0,00"), which left a gap
                // before the pencil. A hidden copy of the text sets the width.
                Text(priceText.isEmpty ? t.pricePlaceholder : priceText)
                    .font(priceFont)
                    .monospacedDigit()
                    .padding(.trailing, 2)
                    .hidden()
                    .overlay {
                        TextField(t.pricePlaceholder, text: $priceText)
                            .keyboardType(.decimalPad)
                            .font(priceFont)
                            .monospacedDigit()
                            .foregroundStyle(theme.primaryText)
                            .focused(focus, equals: .price)
                    }

                if showsEditHints {
                    editHint(for: .price)
                }
            }

            if let subtitle {
                Text(subtitle)
                    .font(.footnote.weight(.medium))
                    .multilineTextAlignment(.center)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    private var priceFont: Font {
        .system(size: 50, weight: .semibold, design: .rounded)
    }

    /// The service's icon, large, over a soft blurred copy of itself: the
    /// one bit of colour on the sheet comes from the icon, not from a card.
    private var icon: some View {
        BrandMarkView(name: name, size: 60)
            .background {
                BrandMarkView(name: name, size: 60)
                    .blur(radius: 16)
                    .opacity(0.22)
                    .offset(y: 4)
            }
            .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
            .animation(.easeInOut(duration: 0.25), value: name)
    }

    private var nameField: some View {
        TextField(t.name, text: $name)
            .font(.system(size: 18, weight: .semibold))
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
        .accessibilityLabel(field == .name ? t.editName : t.editPrice)
        .accessibilityHidden(focus.wrappedValue == field)
        .opacity(focus.wrappedValue == field ? 0 : 1)
        .animation(.easeOut(duration: 0.15), value: focus.wrappedValue)
    }
}
