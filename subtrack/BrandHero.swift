import SwiftUI

// Pieces of the add and edit sheets that carry the service's own colour, so
// every subscription feels like its own thing rather than a generic form.

extension View {
    /// Wraps content in a card tinted with the brand colour of `name`
    /// (Spotify green, Netflix red; a stable colour for unknown names).
    func brandHero(name: String, theme: AppThemeOption) -> some View {
        modifier(BrandHeroBackground(name: name, theme: theme))
    }
}

private struct BrandHeroBackground: ViewModifier {
    let name: String
    let theme: AppThemeOption

    func body(content: Content) -> some View {
        let tint = BrandCatalog.mark(for: name).tint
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
                                colors: [tint.opacity(0.42), tint.opacity(0.10)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                    .overlay {
                        shape.strokeBorder(tint.opacity(0.28), lineWidth: 1)
                    }
            }
            .animation(.easeInOut(duration: 0.3), value: name)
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

/// Calculator-style keypad for the price: big keys, no system keyboard
/// sliding over the form, and a decimal key that matches the app language.
struct AmountPad: View {
    @Binding var text: String
    let decimalSeparator: String
    let theme: AppThemeOption

    private let maxIntegerDigits = 7

    var body: some View {
        let rows: [[Key]] = [
            [.digit("1"), .digit("2"), .digit("3")],
            [.digit("4"), .digit("5"), .digit("6")],
            [.digit("7"), .digit("8"), .digit("9")],
            [.separator, .digit("0"), .delete],
        ]

        VStack(spacing: 6) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(rows[row], id: \.self) { key in
                        Button {
                            press(key)
                        } label: {
                            label(for: key)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(KeyButtonStyle(theme: theme))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func label(for key: Key) -> some View {
        switch key {
        case .digit(let digit):
            Text(digit)
                .font(.system(size: 26, weight: .medium, design: .rounded))
                .foregroundStyle(theme.primaryText)
        case .separator:
            Text(decimalSeparator)
                .font(.system(size: 26, weight: .medium, design: .rounded))
                .foregroundStyle(theme.primaryText)
        case .delete:
            Image(systemName: "delete.left")
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(theme.secondaryText)
        }
    }

    private func press(_ key: Key) {
        HapticManager.selection()

        switch key {
        case .digit(let digit):
            let parts = text.components(separatedBy: decimalSeparator)
            if parts.count == 2 {
                guard parts[1].count < 2 else { return }
            } else {
                guard parts[0].count < maxIntegerDigits else { return }
                // "0" followed by a digit becomes that digit, not "05".
                if text == "0" {
                    text = digit
                    return
                }
            }
            text += digit
        case .separator:
            guard !text.contains(decimalSeparator) else { return }
            text = (text.isEmpty ? "0" : text) + decimalSeparator
        case .delete:
            guard !text.isEmpty else { return }
            text.removeLast()
        }
    }

    private enum Key: Hashable {
        case digit(String)
        case separator
        case delete
    }
}

private struct KeyButtonStyle: ButtonStyle {
    let theme: AppThemeOption

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(configuration.isPressed ? theme.subtleFill : .clear)
            )
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
