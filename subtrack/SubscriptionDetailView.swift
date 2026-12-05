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
    @State private var showDiscardAlert = false
    @State private var isSaving = false
    @State private var hasAppeared = false
    @State private var saveTask: Task<Void, Never>?
    @State private var operationError: String?

    private let originalBillingCycle: BillingCycle
    private let originalNextPaymentDate: Date

    @FocusState private var focusedField: SubscriptionFormField?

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
        ScrollView {
                VStack(spacing: 14) {
                    SubscriptionFormHeader(
                        name: $name,
                        priceText: $priceText,
                        currency: $currency,
                        focus: $focusedField,
                        theme: theme,
                        t: t,
                        subtitle: renewalSummaryText,
                        showsEditHints: true
                    )

                    SubscriptionOptionChips(
                        billingCycle: $billingCycle,
                        nextPaymentDate: $nextPaymentDate,
                        notificationDays: $notificationDays,
                        theme: theme,
                        t: t
                    )

                    deleteButton
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
                .opacity(hasAppeared ? 1 : 0)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.background)
            .safeAreaInset(edge: .top, spacing: 0) {
                SheetTopBar(
                    title: t.edit,
                    theme: theme,
                    onClose: {
                        if hasChanges {
                            focusedField = nil
                            showDiscardAlert = true
                        } else {
                            saveTask?.cancel()
                            dismiss()
                        }
                    }
                )
                .disabled(isSaving)
                .confirmationDialog(
                    t.discardChangesTitle,
                    isPresented: $showDiscardAlert,
                    titleVisibility: .visible
                ) {
                    Button(t.discardChanges, role: .destructive) {
                        saveTask?.cancel()
                        dismiss()
                    }

                    Button(t.keepEditing, role: .cancel) {}
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                SheetPrimaryButton(
                    title: t.save,
                    theme: theme,
                    isLoading: isSaving,
                    isDisabled: hasInvalidChanges
                ) {
                    focusedField = nil
                    saveChanges()
                }
            }
            .onAppear {
                withAnimation(.easeOut(duration: 0.2)) {
                    hasAppeared = true
                }
            }
            .onDisappear {
                saveTask?.cancel()
            }
            // With edits pending, a swipe down must not throw them away
            // silently; ✕ asks first instead.
            .interactiveDismissDisabled(isSaving || hasChanges)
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

    /// 0 while the field holds something that is not a valid price.
    private var price: Double {
        PriceParser.parse(priceText) ?? 0
    }

    /// Whether anything on screen differs from what is stored.
    private var hasChanges: Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines) != subscription.name
            || priceText != PriceParser.editingText(for: subscription.price)
            || currency != subscription.currency
            || billingCycle != subscription.billingCycleEnum
            || !Calendar.current.isDate(nextPaymentDate, inSameDayAs: subscription.nextPaymentDate)
            || notificationDays != Set(subscription.notificationDays)
    }

    /// Blocks saving a subscription with no name or a zero price.
    private var hasInvalidChanges: Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || price <= 0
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

    /// Kept light: it is rarely used and must not compete with Save.
    private var deleteButton: some View {
        Button(role: .destructive) {
            focusedField = nil
            showDeleteAlert = true
        } label: {
            Label(t.deleteSubscription, systemImage: "trash")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.red)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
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
