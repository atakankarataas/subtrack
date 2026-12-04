import SwiftUI
import SwiftData

struct SubscriptionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Bindable var subscription: Subscription
    @State private var name: String
    @State private var priceText: String
    @State private var currency: String
    @State private var billingCycle: BillingCycle
    @State private var nextPaymentDate: Date
    @State private var notificationDays: Set<Int>
    @State private var showDeleteAlert = false
    @State private var isSaving = false
    @State private var hasAppeared = false
    @State private var saveTask: Task<Void, Never>?
    @State private var operationError: String?

    private let originalBillingCycle: BillingCycle
    private let originalNextPaymentDate: Date

    @FocusState private var focusedField: Field?

    enum Field {
        case name
        case price
    }

    /// Called when the user confirms deletion. The owner deletes the model
    /// after this sheet has been dismissed, never while it is still visible.
    private let onDelete: () -> Void

    init(subscription: Subscription, onDelete: @escaping () -> Void) {
        self.subscription = subscription
        self.onDelete = onDelete
        _name = State(initialValue: subscription.name)
        _priceText = State(initialValue: PriceParser.editingText(for: subscription.price))
        _currency = State(initialValue: subscription.currency)
        _billingCycle = State(initialValue: subscription.billingCycleEnum)
        _nextPaymentDate = State(initialValue: subscription.nextPaymentDate)
        _notificationDays = State(initialValue: Set(subscription.notificationDays))
        originalBillingCycle = subscription.billingCycleEnum
        originalNextPaymentDate = subscription.nextPaymentDate
    }
    @AppStorage("selectedTheme") private var selectedTheme = AppThemeOption.mint.rawValue
    @AppStorage("selectedLanguage") private var selectedLanguage = AppLanguageOption.english.rawValue
    @AppStorage("selectedDisplayCurrency") private var selectedDisplayCurrency = DisplayCurrencyOption.tryCurrency.rawValue

    private var theme: AppThemeOption {
        AppThemeOption(rawValue: selectedTheme) ?? .mint
    }

    private var language: AppLanguageOption {
        AppLanguageOption(rawValue: selectedLanguage) ?? .english
    }

    private var t: AppText {
        AppText(language: language)
    }

    private var displayCurrency: String {
        DisplayCurrencyOption.validatedCode(selectedDisplayCurrency)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    header

                    infoCard

                    reminderCard

                    deleteButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 28)
                .opacity(hasAppeared ? 1 : 0)
                .offset(y: hasAppeared ? 0 : 10)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.background)
            .navigationTitle(t.edit)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()

                    Button(t.done) {
                        focusedField = nil
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(t.done) {
                        focusedField = nil
                        saveChanges()
                    }
                    .disabled(isSaving || hasInvalidChanges)
                }
            }
            
            .onAppear {
                withAnimation(.easeOut(duration: 0.28).delay(0.04)) {
                    hasAppeared = true
                }
            }
            .onDisappear {
                saveTask?.cancel()
            }
            .interactiveDismissDisabled(isSaving)
            .confirmationDialog(
                t.deleteSubscriptionTitle,
                isPresented: $showDeleteAlert,
                titleVisibility: .visible
            ) {
                Button(t.cancel, role: .cancel) {}

                Button(t.delete, role: .destructive) {
                    saveTask?.cancel()
                    onDelete()
                    dismiss()
                }
            } message: {
                Text(t.deleteSubscriptionMessage(subscription.name))
            }
            .alert(
                t.errorTitle,
                isPresented: Binding(
                    get: { operationError != nil },
                    set: { if !$0 { operationError = nil } }
                )
            ) {
                Button(t.ok, role: .cancel) {
                    operationError = nil
                }
            } message: {
                Text(operationError ?? "")
            }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            BrandMarkView(name: name, size: 66)
                .animation(.easeInOut(duration: 0.25), value: name)

            Text(name)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundStyle(theme.primaryText)
                .multilineTextAlignment(.center)

            Text(priceSummaryText)
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)

            Text(renewalSummaryText)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(theme.accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    /// 0 while the field holds something that is not a valid price.
    private var price: Double {
        PriceParser.parse(priceText) ?? 0
    }

    /// Blocks saving a subscription with no name or a zero price.
    private var hasInvalidChanges: Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || price <= 0
    }

    private var priceSummaryText: String {
        let displayedPrice = CurrencyHelper.convert(
            price,
            from: currency,
            to: displayCurrency
        )
        let price = CurrencyHelper.format(displayedPrice, currency: displayCurrency)
        let cycle = t.billingCycle(billingCycle)
        let approximation = currency == displayCurrency ? "" : "≈ "

        return "\(approximation)\(price) • \(cycle)"
    }

    /// Reminds the user this renews by itself, and when.
    private var renewalSummaryText: String {
        let days = Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: Date()),
            to: Calendar.current.startOfDay(for: nextPaymentDate)
        ).day ?? 0

        let date = nextPaymentDate.formatted(.dateTime.day().month(.wide).locale(language.locale))

        return "\(t.renewsOn(date)) • \(t.daysRemaining(days))"
    }

    private var infoCard: some View {
        VStack(spacing: 0) {
            fieldRow(title: t.name) {
                TextField(t.name, text: $name)
                    .multilineTextAlignment(.trailing)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.primaryText)
                    .focused($focusedField, equals: .name)
                    .submitLabel(.next)
                    .onSubmit {
                        focusedField = .price
                    }
            }

            divider

            fieldRow(title: t.price) {
                TextField(t.price, text: $priceText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.primaryText)
                    .focused($focusedField, equals: .price)
            }

            divider

            fieldRow(title: t.currency) {
                Menu {
                    ForEach(DisplayCurrencyOption.allCases) { option in
                        let code = option.rawValue
                        Button(currencyLabel(for: code)) {
                            HapticManager.selection()
                            focusedField = nil
                            withAnimation(.easeInOut(duration: 0.18)) {
                                currency = code
                            }
                        }
                    }
                } label: {
                    Text(currencyLabel(for: currency))
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.primaryText)
                }
            }

            divider

            fieldRow(title: t.period) {
                Menu {
                    ForEach(BillingCycle.allCases, id: \.self) { cycle in
                        Button(t.billingCycle(cycle)) {
                            HapticManager.selection()
                            focusedField = nil
                            withAnimation(.easeInOut(duration: 0.18)) {
                                billingCycle = cycle
                            }
                        }
                    }
                } label: {
                    Text(t.billingCycle(billingCycle))
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.primaryText)
                }
            }

            divider

            DatePicker(
                t.nextPayment,
                selection: $nextPaymentDate,
                in: Calendar.current.startOfDay(for: Date())...,
                displayedComponents: .date
            )
            .padding(.vertical, 16)
            .padding(.horizontal, 18)
            .onTapGesture {
                focusedField = nil
            }
        }
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: theme.shadow, radius: 8, y: 4)
    }

    private func currencyLabel(for code: String) -> String {
        "\(code) \(CurrencyHelper.symbol(for: code))"
    }

    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(t.reminder)
                .font(.headline)
                .foregroundStyle(theme.primaryText)

            HStack {
                notificationChip(day: 1)
                notificationChip(day: 3)
                notificationChip(day: 7)
            }

            if !notificationDays.isEmpty {
                ReminderPermissionNote(language: language, theme: theme)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: theme.shadow, radius: 8, y: 4)
        .onTapGesture {
            focusedField = nil
        }
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            focusedField = nil
            showDeleteAlert = true
        } label: {
            Text(t.deleteSubscription)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(.red.opacity(0.10))
                .foregroundStyle(.red)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func fieldRow<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(theme.secondaryText)

            Spacer()

            content()
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 18)
    }

    private var divider: some View {
        Divider()
            .padding(.leading, 18)
    }

    private func notificationChip(day: Int) -> some View {
        let isSelected = notificationDays.contains(day)

        return Button {
            focusedField = nil
            HapticManager.selection()

            withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                if isSelected {
                    notificationDays.remove(day)
                } else {
                    notificationDays.insert(day)
                }
            }
        } label: {
            Text(t.daysBefore(day))
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(isSelected ? .white : theme.primaryText)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background {
                    if isSelected {
                        Capsule().fill(theme.summaryGradient)
                    } else {
                        Capsule().fill(theme.subtleFill)
                    }
                }
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.94))
    }

    private func saveChanges() {
        guard saveTask == nil else { return }

        saveTask = Task { @MainActor in
            isSaving = true
            let rate = ExchangeRateService.lastKnownRate(for: currency)

            let previousValues = (
                name: subscription.name,
                price: subscription.price,
                currency: subscription.currency,
                billingCycle: subscription.billingCycleEnum,
                nextPaymentDate: subscription.nextPaymentDate,
                notificationDays: subscription.notificationDays,
                billingAnchorDate: subscription.billingAnchorDate,
                rate: subscription.exchangeRateToTRY,
                priceInTRY: subscription.priceInTRY,
                lastRateUpdateDate: subscription.lastRateUpdateDate
            )

            subscription.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            subscription.price = price
            subscription.currency = currency
            subscription.billingCycleEnum = billingCycle
            subscription.nextPaymentDate = nextPaymentDate
            subscription.notificationDays = notificationDays.sorted()

            let calendar = Calendar.current
            let scheduleChanged = billingCycle != originalBillingCycle
                || !calendar.isDate(nextPaymentDate, inSameDayAs: originalNextPaymentDate)

            if scheduleChanged {
                subscription.billingAnchorDate = nextPaymentDate
            }

            subscription.exchangeRateToTRY = rate
            subscription.priceInTRY = (price * rate * 100).rounded() / 100
            subscription.lastRateUpdateDate = Date()

            do {
                try modelContext.save()
                HapticManager.success()
                isSaving = false
                saveTask = nil
                // Close first: the permission prompt can take seconds to
                // appear and the button must not spin meanwhile.
                dismiss()

                await NotificationManager.finishSave(
                    remindersRequested: !notificationDays.isEmpty,
                    in: modelContext
                )

                guard currency != "TRY" else { return }

                let refreshedRate = await ExchangeRateService.rateToTRY(from: currency)

                // The user may have deleted it while the rate was loading.
                guard !subscription.isDeleted, subscription.modelContext != nil else { return }

                subscription.exchangeRateToTRY = refreshedRate
                subscription.priceInTRY = (price * refreshedRate * 100).rounded() / 100
                subscription.lastRateUpdateDate = Date()

                do {
                    try modelContext.save()
                    NotificationManager.rescheduleAll(in: modelContext)
                } catch {
                    print("Rate refresh save error: \(error.localizedDescription)")
                }
            } catch {
                subscription.name = previousValues.name
                subscription.price = previousValues.price
                subscription.currency = previousValues.currency
                subscription.billingCycleEnum = previousValues.billingCycle
                subscription.nextPaymentDate = previousValues.nextPaymentDate
                subscription.notificationDays = previousValues.notificationDays
                subscription.billingAnchorDate = previousValues.billingAnchorDate
                subscription.exchangeRateToTRY = previousValues.rate
                subscription.priceInTRY = previousValues.priceInTRY
                subscription.lastRateUpdateDate = previousValues.lastRateUpdateDate
                isSaving = false
                saveTask = nil
                operationError = t.updateError
            }
        }
    }
}
