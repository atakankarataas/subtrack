import SwiftUI
import SwiftData

struct AddSubscriptionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name = ""
    @State private var price = ""
    @State private var currency = "TRY"
    @State private var billingCycle: BillingCycle = .monthly
    @State private var nextPaymentDate = Date()
    @State private var notificationDays: Set<Int> = [1, 3, 7]
    @State private var isSaving = false
    @State private var hasAppeared = false
    @State private var saveTask: Task<Void, Never>?
    @State private var operationError: String?

    @FocusState private var focusedField: SubscriptionFormField?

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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    SubscriptionFormHeader(
                        name: $name,
                        priceText: $price,
                        currency: $currency,
                        focus: $focusedField,
                        theme: theme,
                        t: t
                    )

                    quickPicks

                    SubscriptionScheduleCard(
                        billingCycle: $billingCycle,
                        nextPaymentDate: $nextPaymentDate,
                        theme: theme,
                        t: t
                    )

                    SubscriptionReminderCard(
                        notificationDays: $notificationDays,
                        theme: theme,
                        t: t,
                        language: language
                    )
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
                .opacity(hasAppeared ? 1 : 0)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.background)
            .safeAreaInset(edge: .bottom) { addButton }
            .navigationTitle(t.newSubscription)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // No keyboard "Done" bar: it sat on top of the Add button.
                // Add stays above the keyboard and finishes the flow.
                ToolbarItem(placement: .topBarLeading) {
                    Button(t.cancel) {
                        saveTask?.cancel()
                        dismiss()
                    }
                    .disabled(isSaving)
                }
            }
        }
        .onAppear {
            currency = DisplayCurrencyOption.validatedCode(selectedDisplayCurrency)
            withAnimation(.easeOut(duration: 0.2)) {
                hasAppeared = true
            }
        }
        .onDisappear {
            saveTask?.cancel()
        }
        .interactiveDismissDisabled(isSaving)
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

    /// Tapping a well-known service fills the name in, which is how most
    /// subscriptions get added.
    private var quickPicks: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(BrandCatalog.popularNames, id: \.self) { suggestion in
                    let isSelected = name == suggestion
                    Button {
                        HapticManager.selection()
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                            name = suggestion
                        }
                        focusedField = .price
                    } label: {
                        HStack(spacing: 6) {
                            BrandMarkView(name: suggestion, size: 20)

                            Text(suggestion)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(theme.primaryText)
                        }
                        .padding(.leading, 6)
                        .padding(.trailing, 10)
                        .frame(height: 32)
                        .background(theme.card)
                        .clipShape(Capsule())
                        .overlay {
                            Capsule().strokeBorder(isSelected ? theme.accent : theme.hairline, lineWidth: isSelected ? 1.5 : 0.5)
                        }
                    }
                    .buttonStyle(PressableButtonStyle(pressedScale: 0.95))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
        .padding(.horizontal, -16)
    }

    private var addButton: some View {
        Button {
            focusedField = nil
            saveSubscription()
        } label: {
            Group {
                if isSaving {
                    ProgressView()
                        .tint(theme.onAccent)
                } else {
                    Text(t.add)
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(isFormInvalid && !isSaving ? theme.subtleFill : theme.accent)
            .foregroundStyle(isFormInvalid && !isSaving ? theme.secondaryText : theme.onAccent)
            .clipShape(Capsule())
        }
        .disabled(isFormInvalid || isSaving)
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(theme.background)
    }

    private var parsedPrice: Double? {
        PriceParser.parse(price)
    }

    private var isFormInvalid: Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || parsedPrice == nil
    }

    private func saveSubscription() {
        guard let priceValue = parsedPrice, saveTask == nil else { return }

        saveTask = Task { @MainActor in
            isSaving = true
            let rate = ExchangeRateService.lastKnownRate(for: currency)

            let priceInTRY = (priceValue * rate * 100).rounded() / 100

            let subscription = Subscription(
                name: BrandCatalog.displayName(for: name),
                price: priceValue,
                currency: currency,
                priceInTRY: priceInTRY,
                exchangeRateToTRY: rate,
                billingCycle: billingCycle,
                nextPaymentDate: nextPaymentDate,
                notificationDays: notificationDays.sorted(),
                lastRateUpdateDate: Date(),
                billingAnchorDate: nextPaymentDate
            )

            modelContext.insert(subscription)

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
                subscription.priceInTRY = (priceValue * refreshedRate * 100).rounded() / 100
                subscription.lastRateUpdateDate = Date()

                do {
                    try modelContext.save()
                    NotificationManager.rescheduleAll(in: modelContext)
                } catch {
                    print("Rate refresh save error: \(error.localizedDescription)")
                }
            } catch {
                modelContext.delete(subscription)
                isSaving = false
                saveTask = nil
                operationError = t.saveError
            }
        }
    }
}
