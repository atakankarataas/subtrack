import SwiftUI
import SwiftData

/// A month grid of upcoming payments: each day shows the icons of what is
/// due, tapping a day lists those payments below the grid.
struct CalendarView: View {
    @Query private var subscriptions: [Subscription]

    @AppStorage("selectedTheme") private var selectedTheme = AppThemeOption.mint.rawValue
    @AppStorage("selectedLanguage") private var selectedLanguage = AppLanguageOption.english.rawValue
    @AppStorage("selectedDisplayCurrency") private var selectedDisplayCurrency = DisplayCurrencyOption.tryCurrency.rawValue

    @State private var monthOffset = 0
    @State private var selectedDay: Date?

    /// Payment dates are only projected forward, so the calendar starts at
    /// the current month and looks a year ahead.
    private let maximumMonthOffset = 11

    private var theme: AppThemeOption { AppThemeOption(rawValue: selectedTheme) ?? .mint }
    private var language: AppLanguageOption { AppLanguageOption(rawValue: selectedLanguage) ?? .english }
    private var t: AppText { AppText(language: language) }
    private var displayCurrency: String { DisplayCurrencyOption.validatedCode(selectedDisplayCurrency) }

    /// Gregorian calendar in the app language, so weeks start on Monday in
    /// Turkish and on Sunday in English.
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = language.locale
        calendar.timeZone = .current
        return calendar
    }

    private var monthStart: Date {
        let thisMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: Date()))!
        return calendar.date(byAdding: .month, value: monthOffset, to: thisMonth)!
    }

    private var payments: [Payment] {
        guard let interval = calendar.dateInterval(of: .month, for: monthStart) else { return [] }

        return subscriptions
            .flatMap { subscription in
                RenewalService.upcomingDates(for: subscription, count: projectionCount(for: subscription))
                    .filter { interval.contains($0) && $0 >= calendar.startOfDay(for: Date()) }
                    .map { Payment(date: $0, subscription: subscription) }
            }
            .sorted { $0.date < $1.date }
    }

    var body: some View {
        let payments = payments
        let byDay = Dictionary(grouping: payments) { calendar.startOfDay(for: $0.date) }

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                monthHeader(total: total(of: payments))

                VStack(spacing: 6) {
                    weekdayRow
                    dayGrid(byDay: byDay)
                }
                .padding(12)
                .background(theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                paymentList(selectedDay.map { byDay[$0] ?? [] } ?? payments)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background { theme.tintedBackground }
        .navigationTitle(t.calendar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .animation(.easeInOut(duration: 0.2), value: monthOffset)
        .animation(.easeInOut(duration: 0.15), value: selectedDay)
    }

    // MARK: - Header

    private func monthHeader(total: Double) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(monthStart.formatted(.dateTime.month(.wide).year().locale(language.locale)).capitalized(with: language.locale))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)

                Text("\(t.monthTotal) · \(CurrencyHelper.format(total, currency: displayCurrency))")
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(theme.secondaryText)
                    .contentTransition(.numericText())
            }

            Spacer()

            HStack(spacing: 8) {
                monthButton(systemImage: "chevron.left", isEnabled: monthOffset > 0) {
                    monthOffset -= 1
                }
                monthButton(systemImage: "chevron.right", isEnabled: monthOffset < maximumMonthOffset) {
                    monthOffset += 1
                }
            }
        }
        .padding(.horizontal, 2)
    }

    private func monthButton(systemImage: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticManager.selection()
            selectedDay = nil
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isEnabled ? theme.primaryText : theme.secondaryText.opacity(0.4))
                .frame(width: 36, height: 36)
                .background(theme.subtleFill, in: Circle())
        }
        .disabled(!isEnabled)
        .buttonStyle(PressableButtonStyle(pressedScale: 0.9))
    }

    // MARK: - Grid

    private var weekdayRow: some View {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        let ordered = Array(symbols[first...] + symbols[..<first])

        return HStack(spacing: 0) {
            ForEach(Array(ordered.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.secondaryText)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func dayGrid(byDay: [Date: [Payment]]) -> some View {
        let days = gridDays
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

        return LazyVGrid(columns: columns, spacing: 4) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                if let day {
                    dayCell(day, payments: byDay[day] ?? [])
                } else {
                    Color.clear.frame(height: 54)
                }
            }
        }
    }

    /// The month's days, padded with `nil` so the 1st lands on its weekday.
    private var gridDays: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: monthStart) else { return [] }
        let weekday = calendar.component(.weekday, from: monthStart)
        let leading = (weekday - calendar.firstWeekday + 7) % 7

        return Array(repeating: nil, count: leading) + range.map {
            calendar.date(byAdding: .day, value: $0 - 1, to: monthStart)
        }
    }

    private func dayCell(_ day: Date, payments: [Payment]) -> some View {
        let isToday = calendar.isDateInToday(day)
        let isSelected = selectedDay == day
        let isPast = day < calendar.startOfDay(for: Date())

        return Button {
            HapticManager.selection()
            selectedDay = isSelected ? nil : day
        } label: {
            VStack(spacing: 4) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.system(size: 14, weight: isToday ? .bold : .medium, design: .rounded))
                    .foregroundStyle(isToday ? theme.accent : (isPast ? theme.secondaryText.opacity(0.5) : theme.primaryText))

                iconStack(payments)
                    .frame(height: 20)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? theme.accent.opacity(0.18) : .clear)
            }
            .overlay {
                if isToday {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(theme.accent.opacity(0.6), lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(for: day, payments: payments))
    }

    @ViewBuilder
    private func iconStack(_ payments: [Payment]) -> some View {
        if payments.isEmpty {
            Color.clear
        } else if payments.count == 1 {
            BrandMarkView(name: payments[0].subscription.name, size: 18)
        } else {
            HStack(spacing: -7) {
                BrandMarkView(name: payments[0].subscription.name, size: 18)
                    .zIndex(1)
                if payments.count == 2 {
                    BrandMarkView(name: payments[1].subscription.name, size: 18)
                } else {
                    Text("+\(payments.count - 1)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.primaryText)
                        .frame(width: 18, height: 18)
                        .background(theme.elevatedCard, in: Circle())
                }
            }
        }
    }

    // MARK: - List

    @ViewBuilder
    private func paymentList(_ items: [Payment]) -> some View {
        if items.isEmpty {
            Text(selectedDay == nil ? t.noPaymentsThisMonth : t.noPaymentsThisDay)
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, payment in
                    if index > 0 {
                        Rectangle().fill(theme.hairline).frame(height: 0.5).padding(.leading, 66)
                    }
                    paymentRow(payment)
                }
            }
            .background(theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func paymentRow(_ payment: Payment) -> some View {
        HStack(spacing: 12) {
            BrandMarkView(name: payment.subscription.name, size: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text(payment.subscription.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)

                Text(payment.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated).locale(language.locale)))
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
            }

            Spacer(minLength: 8)

            Text(CurrencyHelper.format(payment.subscription.price, currency: payment.subscription.currency))
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(theme.primaryText)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // MARK: - Helpers

    private func total(of payments: [Payment]) -> Double {
        payments.reduce(0) {
            $0 + CurrencyHelper.convert($1.subscription.price, from: $1.subscription.currency, to: displayCurrency)
        }
    }

    /// Enough cycles to cover the 12 months the calendar can show.
    private func projectionCount(for subscription: Subscription) -> Int {
        switch subscription.billingCycleEnum {
        case .weekly: return 56
        case .monthly: return 13
        case .yearly: return 2
        }
    }

    private func accessibilityLabel(for day: Date, payments: [Payment]) -> String {
        let date = day.formatted(.dateTime.day().month(.wide).locale(language.locale))
        guard !payments.isEmpty else { return date }
        return ([date] + payments.map(\.subscription.name)).joined(separator: ", ")
    }

    private struct Payment {
        let date: Date
        let subscription: Subscription
    }
}
